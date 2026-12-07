import {
  adminMfaRefusal,
  createManageUserHandler,
  isDemoAccount,
  tokenAssuranceLevel,
  type ManageUserDependencies,
} from "./handler.ts";

function assertEquals(actual: unknown, expected: unknown): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

const CLUB_A = "a1000000-0000-0000-0000-000000000001";
const CLUB_B = "b1000000-0000-0000-0000-000000000001";
const ADMIN = "a2000000-0000-0000-0000-000000000001";
const TARGET = "a2000000-0000-0000-0000-000000000002";

// Le vrai handler HTTP est exécuté ; seuls Auth et les réponses de la base
// sont simulés. Les traces prouvent qu'aucune opération privilégiée n'a été
// déclenchée après un refus (pas seulement qu'une fonction booléenne est fausse).
function fixture() {
  const events: string[] = [];
  const state = {
    jwtValid: true,
    caller: { id: ADMIN, club_id: CLUB_A, role: "admin", status: "active" },
    profileError: null as unknown,
    permissionData: true as unknown,
    permissionError: null as unknown,
    targetClub: CLUB_A,
    targetRole: "pronostiqueur",
    targetStatus: "active",
    adminCount: 2,
    memberCount: 1,
    subscription: null as null | { status: string; current_period_end: string },
    erased: false,
    profileDeleted: false,
    targetContactEmail: null as string | null,
    token: "verified-token",
    factors: [] as { status: string }[],
  };
  const alerts: string[] = [];

  function query() {
    const filters: Record<string, unknown> = {};
    const excluded: Record<string, unknown> = {};
    let deleting = false;
    const result: Record<string, unknown> = {
      select: () => result,
      eq: (key: string, value: unknown) => {
        filters[key] = value;
        return result;
      },
      neq: (key: string, value: unknown) => {
        excluded[key] = value;
        return result;
      },
      single: () => {
        events.push("db.lookupCaller");
        assertEquals(filters.id, ADMIN);
        return Promise.resolve({
          data: state.caller,
          error: state.profileError,
        });
      },
      maybeSingle: () => {
        events.push("db.lookupTarget");
        const matches = filters.id === TARGET &&
          filters.club_id === state.targetClub;
        return Promise.resolve({
          data: state.profileDeleted
            ? null
            : matches
            ? {
              id: TARGET,
              role: state.targetRole,
              status: state.targetStatus,
              contact_email: state.targetContactEmail,
            }
            : null,
          error: null,
        });
      },
      delete: () => {
        deleting = true;
        return result;
      },
      then: (
        resolve: (value: unknown) => unknown,
        reject: (reason: unknown) => unknown,
      ) => {
        if (deleting) {
          events.push("db.deleteProfile");
          assertEquals(filters.id, ADMIN);
          state.profileDeleted = true;
          return Promise.resolve({ data: null, error: null }).then(
            resolve,
            reject,
          );
        }
        assertEquals(filters.club_id, CLUB_A);
        const count = excluded.id ? state.memberCount : state.adminCount;
        return Promise.resolve({ count, error: null }).then(resolve, reject);
      },
    };
    return result;
  }

  const makeClient = (_url: string, key: string, options: {
    global?: { headers?: Record<string, string> };
  }) => {
    if (key === "anon-test") {
      assertEquals(
        options.global?.headers?.Authorization,
        `Bearer ${state.token}`,
      );
      return {
        auth: {
          getUser: (token: string) => {
            events.push("auth.verify");
            assertEquals(token, state.token);
            return Promise.resolve({
              data: {
                user: state.jwtValid
                  ? { id: ADMIN, factors: state.factors }
                  : null,
              },
              error: state.jwtValid ? null : new Error("expired"),
            });
          },
        },
        rpc: (name: string) => {
          events.push("permission.check");
          assertEquals(name, "is_admin");
          return Promise.resolve({
            data: state.permissionData,
            error: state.permissionError,
          });
        },
      };
    }
    assertEquals(key, "service-test");
    if (options.global) {
      assertEquals(options.global.headers?.["x-club-id"], CLUB_A);
    }
    return {
      from: (table: string) => {
        if (table === "club_subscriptions") {
          const sub: Record<string, unknown> = {
            select: () => sub,
            eq: () => sub,
            maybeSingle: () =>
              Promise.resolve({ data: state.subscription, error: null }),
          };
          return sub;
        }
        assertEquals(table, "profiles");
        return query();
      },
      rpc: (name: string, args: unknown) => {
        if (name === "erase_empty_club") {
          events.push("db.eraseClub");
          assertEquals(args, { p_club_id: CLUB_A });
          state.erased = true;
          return Promise.resolve({ error: null });
        }
        events.push("db.prepareDeletion");
        assertEquals(name, "prepare_profile_for_hard_deletion");
        assertEquals(args, { p_profile_id: ADMIN });
        return Promise.resolve({ error: null });
      },
      auth: {
        admin: {
          getUserById: (id: string) => {
            events.push("auth.lookupTarget");
            assertEquals(id, TARGET);
            return Promise.resolve({
              data: { user: { email: "member@example.invalid" } },
              error: null,
            });
          },
          generateLink: () => {
            events.push("auth.generateLink");
            return Promise.resolve({
              data: {
                properties: {
                  action_link:
                    "https://auth.example.invalid/verify?token=one-use-token",
                },
              },
              error: null,
            });
          },
          deleteUser: (id: string) => {
            events.push("auth.deleteUser");
            assertEquals(id, ADMIN);
            return Promise.resolve({ error: null });
          },
        },
      },
    };
  };

  const env: Record<string, string | undefined> = {
    SUPABASE_URL: "https://database.example.invalid",
    SUPABASE_ANON_KEY: "anon-test",
    SUPABASE_SERVICE_ROLE_KEY: "service-test",
    PUBLIC_APP_URL: "https://app.example.invalid/",
  };
  const handler = createManageUserHandler({
    createClient:
      makeClient as unknown as ManageUserDependencies["createClient"],
    getEnv: (name) => env[name],
    notifyAdminPasswordReset: (email) => {
      alerts.push(email);
      return Promise.resolve();
    },
  });
  const request = (body: Record<string, unknown>) =>
    handler(
      new Request(
        "https://edge.example.invalid/manage-user",
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${state.token}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(body),
        },
      ),
    );
  return { events, state, handler, request, alerts, env };
}

function assertNoPrivilegedAction(events: string[]): void {
  assertEquals(
    events.filter((event) =>
      [
        "db.lookupTarget",
        "db.prepareDeletion",
        "db.deleteProfile",
        "auth.lookupTarget",
        "auth.generateLink",
        "auth.deleteUser",
      ].includes(event)
    ),
    [],
  );
}

Deno.test("manage-user : JWT expiré refusé avant toute lecture privilégiée", async () => {
  const f = fixture();
  f.state.jwtValid = false;
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    401,
  );
  assertEquals(f.events, ["auth.verify"]);
});

Deno.test("manage-user : joueur refusé malgré un rôle et un club falsifiés dans le corps", async () => {
  const f = fixture();
  f.state.caller.role = "pronostiqueur";
  assertEquals(
    (await f.request({
      action: "reset-password",
      userId: TARGET,
      role: "admin",
      club_id: CLUB_B,
    })).status,
    403,
  );
  assertNoPrivilegedAction(f.events);
  assertEquals(f.events.includes("permission.check"), false);
});

for (const status of ["pending", "archived"]) {
  Deno.test(`manage-user : administrateur ${status} refusé`, async () => {
    const f = fixture();
    f.state.caller.status = status;
    assertEquals(
      (await f.request({ action: "delete", userId: TARGET })).status,
      403,
    );
    assertNoPrivilegedAction(f.events);
  });
}

for (const action of ["reset-password", "delete"]) {
  Deno.test(`manage-user : club suspendu, ${action} refusé sans effet`, async () => {
    const f = fixture();
    f.state.permissionData = false;
    assertEquals((await f.request({ action, userId: TARGET })).status, 403);
    assertEquals(f.events.includes("permission.check"), true);
    assertNoPrivilegedAction(f.events);
  });
}

for (const data of [null, "true", { allowed: true }]) {
  Deno.test(`manage-user : permission inattendue ${JSON.stringify(data)} refusée`, async () => {
    const f = fixture();
    f.state.permissionData = data;
    assertEquals(
      (await f.request({ action: "reset-password", userId: TARGET })).status,
      403,
    );
    assertNoPrivilegedAction(f.events);
  });
}

Deno.test("manage-user : erreur SQL refusée même avec data=true", async () => {
  const f = fixture();
  f.state.permissionError = { code: "permission_lookup_failed" };
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    403,
  );
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user : admin actif, réinitialisation de son club conservée", async () => {
  const f = fixture();
  const response = await f.request({
    action: "reset-password",
    userId: TARGET,
  });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), {
    reset: true,
    resetLink:
      "https://app.example.invalid/#/auth/new-password?recovery=1&token_hash=one-use-token",
  });
  assertEquals(
    f.events.indexOf("permission.check") <
      f.events.indexOf("auth.generateLink"),
    true,
  );
});

for (const action of ["reset-password", "delete"]) {
  Deno.test(`manage-user : admin A ne peut pas ${action} un compte B`, async () => {
    const f = fixture();
    f.state.targetClub = CLUB_B;
    assertEquals(
      (await f.request({ action, userId: TARGET, club_id: CLUB_B })).status,
      404,
    );
    assertEquals(f.events.includes("auth.generateLink"), false);
    assertEquals(f.events.includes("auth.deleteUser"), false);
    assertEquals(f.events.includes("db.prepareDeletion"), false);
  });
}

Deno.test("manage-user : même JWT, suspension prise en compte à la requête suivante", async () => {
  const f = fixture();
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    200,
  );
  f.state.permissionData = false;
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    403,
  );
  assertEquals(
    f.events.filter((event) => event === "permission.check").length,
    2,
  );
  assertEquals(
    f.events.filter((event) => event === "auth.generateLink").length,
    1,
  );
});

for (const role of ["admin", "pronostiqueur"]) {
  Deno.test(`manage-user : ${role} d'un club suspendu peut demander son propre effacement`, async () => {
    const f = fixture();
    f.state.caller.role = role;
    f.state.permissionData = false;
    // Même un userId malveillant ne permet pas de désigner une autre personne.
    const response = await f.request({ action: "delete-self", userId: TARGET });
    assertEquals(response.status, 200);
    assertEquals(await response.json(), { deleted: true });
    assertEquals(f.state.profileDeleted, true);
    assertEquals(f.events.includes("permission.check"), false);
    assertEquals(f.events.includes("auth.deleteUser"), true);
  });
}

Deno.test("manage-user : dernier admin protégé aussi dans un club suspendu", async () => {
  const f = fixture();
  f.state.permissionData = false;
  f.state.adminCount = 1;
  assertEquals((await f.request({ action: "delete-self" })).status, 409);
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user : admin seul sans abonnement payé : le club est effacé avec lui", async () => {
  const f = fixture();
  f.state.adminCount = 1;
  f.state.memberCount = 0;
  const response = await f.request({ action: "delete-self" });
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { deleted: true, club_erased: true });
  assertEquals(f.state.erased, true);
});

Deno.test("manage-user : admin seul avec abonnement payé en cours : refusé, rien n'est supprimé", async () => {
  const f = fixture();
  f.state.adminCount = 1;
  f.state.memberCount = 0;
  f.state.subscription = {
    status: "active",
    current_period_end: new Date(Date.now() + 86_400_000).toISOString(),
  };
  assertEquals((await f.request({ action: "delete-self" })).status, 409);
  assertEquals(f.state.erased, false);
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user : profil introuvable ne donne aucun droit admin", async () => {
  const f = fixture();
  f.state.profileError = { code: "profile_not_found" };
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    403,
  );
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user : les comptes de démonstration sont reconnus", () => {
  assertEquals(isDemoAccount("de000000-0000-4000-8000-000000000001"), true);
  assertEquals(isDemoAccount("DE000000-0000-4000-8000-000000000012"), true);
  assertEquals(isDemoAccount("1f0e8a2c-0000-4000-8000-000000000001"), false);
});

Deno.test("manage-user : réinitialiser un autre admin le prévient par e-mail", async () => {
  const f = fixture();
  f.state.targetRole = "admin";
  f.state.targetContactEmail = "autre-admin@example.invalid";
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    200,
  );
  assertEquals(f.alerts, ["autre-admin@example.invalid"]);
});

Deno.test("manage-user : réinitialiser un joueur n'envoie pas d'alerte", async () => {
  const f = fixture();
  f.state.targetContactEmail = "joueur@example.invalid";
  assertEquals(
    (await f.request({ action: "reset-password", userId: TARGET })).status,
    200,
  );
  assertEquals(f.alerts, []);
});

Deno.test("manage-user : un corps plus long que déclaré est refusé", async () => {
  const f = fixture();
  const big = JSON.stringify({ action: "reset-password", userId: TARGET, pad: "x".repeat(20_000) });
  const stream = new ReadableStream({
    start(controller) {
      controller.enqueue(new TextEncoder().encode(big));
      controller.close();
    },
  });
  const response = await f.handler(
    new Request("https://edge.example.invalid/manage-user", {
      method: "POST",
      headers: {
        Authorization: "Bearer verified-token",
        "Content-Type": "application/json",
        "content-length": "10",
      },
      body: stream,
      // @ts-ignore: requis par Deno pour un corps en flux.
      duplex: "half",
    }),
  );
  assertEquals(response.status, 413);
  assertNoPrivilegedAction(f.events);
});

// Double authentification des administrateurs (audit du 26/11/2026, point 39).

function fakeJwt(claims: Record<string, unknown>): string {
  const encode = (value: unknown) =>
    btoa(JSON.stringify(value)).replace(/=+$/, "").replace(/\+/g, "-")
      .replace(/\//g, "_");
  return `${encode({ alg: "HS256" })}.${encode(claims)}.signature`;
}

Deno.test("manage-user 2FA : niveau lu dans le jeton, illisible = aal1", () => {
  assertEquals(tokenAssuranceLevel(fakeJwt({ aal: "aal2" })), "aal2");
  assertEquals(tokenAssuranceLevel(fakeJwt({ aal: "aal1" })), "aal1");
  assertEquals(tokenAssuranceLevel("pas-un-jeton"), "aal1");
  assertEquals(tokenAssuranceLevel("a.%%%.b"), "aal1");
});

Deno.test("manage-user 2FA : règle sans obligation", () => {
  assertEquals(
    adminMfaRefusal({ aal: "aal1", hasVerifiedFactor: false, required: false }),
    null,
  );
  assertEquals(
    adminMfaRefusal({ aal: "aal1", hasVerifiedFactor: true, required: false })
      ?.code,
    "mfa_required",
  );
  assertEquals(
    adminMfaRefusal({ aal: "aal2", hasVerifiedFactor: true, required: true }),
    null,
  );
  assertEquals(
    adminMfaRefusal({ aal: "aal1", hasVerifiedFactor: false, required: true })
      ?.code,
    "mfa_enrollment_required",
  );
});

Deno.test("manage-user 2FA : admin avec code activé mais non saisi, refusé avant toute action", async () => {
  const f = fixture();
  f.state.factors = [{ status: "verified" }];
  const response = await f.request({ action: "reset-password", userId: TARGET });
  assertEquals(response.status, 403);
  assertEquals((await response.json()).code, "mfa_required");
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user 2FA : admin avec code saisi (aal2), lien créé", async () => {
  const f = fixture();
  f.state.factors = [{ status: "verified" }];
  f.state.token = fakeJwt({ sub: ADMIN, aal: "aal2" });
  const response = await f.request({ action: "reset-password", userId: TARGET });
  assertEquals(response.status, 200);
  assertEquals(f.events.includes("auth.generateLink"), true);
});

Deno.test("manage-user 2FA : facteur non terminé (unverified) ne bloque pas", async () => {
  const f = fixture();
  f.state.factors = [{ status: "unverified" }];
  const response = await f.request({ action: "reset-password", userId: TARGET });
  assertEquals(response.status, 200);
});

Deno.test("manage-user 2FA : obligation serveur, admin sans code refusé", async () => {
  const f = fixture();
  f.env.ADMIN_MFA_REQUIRED = "true";
  const response = await f.request({ action: "delete", userId: TARGET });
  assertEquals(response.status, 403);
  assertEquals((await response.json()).code, "mfa_enrollment_required");
  assertNoPrivilegedAction(f.events);
});

Deno.test("manage-user 2FA : la suppression de son propre compte ne demande pas de code", async () => {
  const f = fixture();
  f.state.factors = [{ status: "verified" }];
  f.env.ADMIN_MFA_REQUIRED = "true";
  const response = await f.request({ action: "delete-self" });
  assertEquals(response.status, 200);
});
