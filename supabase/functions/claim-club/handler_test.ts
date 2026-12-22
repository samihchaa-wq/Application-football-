import { createClaimClubHandler } from "./handler.ts";
import {
  CURRENT_CLUB_CONTRACT_VERSION,
  CURRENT_TERMS_VERSION,
} from "./consent.ts";

function assertEquals(actual: unknown, expected: unknown): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

const ENV: Record<string, string> = {
  SUPABASE_URL: "https://example.supabase.co",
  SUPABASE_ANON_KEY: "anon-key",
  SUPABASE_SERVICE_ROLE_KEY: "service-key",
};

type Opts = {
  user?: { id: string } | null;
  existingProfile?: boolean;
  rateAllowed?: boolean;
  inviteClub?: { id: string; name: string } | null;
  inviteFailureReason?: string;
  foundClubError?: unknown;
  // Identifiants déjà pris au moment de l'enregistrement.
  takenUsernames?: string[];
  env?: Record<string, string>;
};

function fixture(opts: Opts = {}) {
  const {
    user = { id: "user-1" },
    existingProfile = false,
    rateAllowed = true,
    inviteClub = { id: "club-1", name: "FC Test" },
    inviteFailureReason = "unknown",
    foundClubError = null,
    takenUsernames = [],
    env = ENV,
  } = opts;
  const calls: Record<string, unknown>[] = [];

  const handler = createClaimClubHandler({
    createClient: ((_url: string, key: string, options: any) => {
      const scopedClub = options?.global?.headers?.["x-club-id"];
      const isAdmin = key === "service-key";
      return {
        auth: {
          getUser: () =>
            Promise.resolve(
              user
                ? { data: { user }, error: null }
                : { data: { user: null }, error: { message: "bad jwt" } },
            ),
          admin: {
            updateUserById: (id: string, attrs: unknown) => {
              calls.push({ updateUser: id, attrs });
              return Promise.resolve({ error: null });
            },
          },
        },
        from: (table: string) => {
          const chain: any = {
            select: () => chain,
            update: (values: any) => {
              chain.values = values;
              return chain;
            },
            eq: () => chain,
            maybeSingle: () =>
              Promise.resolve({
                data: existingProfile ? { id: "user-1" } : null,
                error: null,
              }),
            then: (resolve: (v: unknown) => void) => {
              const username = chain.values?.username;
              calls.push({ update: table, club: scopedClub, username });
              resolve({
                error: takenUsernames.includes(username)
                  ? { code: "23505", message: "duplicate key" }
                  : null,
              });
            },
          };
          return chain;
        },
        rpc: (name: string, args: any) => {
          calls.push({ rpc: name, admin: isAdmin, club: scopedClub });
          switch (name) {
            case "consume_registration_rate_limit":
              return Promise.resolve({ data: rateAllowed, error: null });
            case "create_club":
              return Promise.resolve({
                data: { id: "club-new", name: args.p_name },
                error: null,
              });
            case "club_for_invite_code":
              return Promise.resolve({
                data: inviteClub ? [inviteClub] : [],
                error: null,
              });
            case "invite_code_failure_reason":
              return Promise.resolve({ data: inviteFailureReason, error: null });
            case "internal_next_free_username": {
              const base = args.p_base as string;
              const skip = args.p_skip as string[];
              const all = [base, `${base}2`, `${base}3`];
              const free = all.find((candidate) => !skip.includes(candidate));
              return Promise.resolve({ data: free ?? null, error: null });
            }
            case "found_club":
              return Promise.resolve({ data: null, error: foundClubError });
            default:
              return Promise.resolve({ data: null, error: null });
          }
        },
      };
    }) as any,
    getEnv: (name) => env[name],
  });
  return { handler, calls };
}

const BASE_BODY = {
  firstName: "Thomas",
  lastName: "Durand",
  acceptedTermsVersion: CURRENT_TERMS_VERSION,
  ageConfirmation: "15_or_more",
};

function request(
  body: unknown = { ...BASE_BODY, mode: "join", inviteCode: "ABCD2345" },
  auth: string | null = "Bearer user-jwt",
  method = "POST",
): Request {
  return new Request("https://example.test", {
    method,
    headers: auth ? { Authorization: auth } : {},
    body: method === "POST" ? JSON.stringify(body) : undefined,
  });
}

async function status(handler: (r: Request) => Promise<Response>, r: Request) {
  const response = await handler(r);
  return { status: response.status, body: await response.json() };
}

Deno.test("une autre méthode que POST est refusée", async () => {
  const { handler } = fixture();
  const response = await handler(request(null, null, "GET"));
  assertEquals(response.status, 405);
});

Deno.test("sans connexion, rien n'est lu ni écrit", async () => {
  const { handler, calls } = fixture();
  assertEquals((await status(handler, request(undefined, null))).status, 401);
  assertEquals(calls, []);
});

Deno.test("jeton invalide : refusé avant toute écriture", async () => {
  const { handler, calls } = fixture({ user: null });
  assertEquals((await status(handler, request())).status, 401);
  assertEquals(calls.filter((c) => c.update || c.updateUser), []);
});

Deno.test("corps illisible ou trop gros : 400 puis 413", async () => {
  const { handler } = fixture();
  const bad = new Request("https://example.test", {
    method: "POST",
    headers: { Authorization: "Bearer x" },
    body: "pas du json",
  });
  assertEquals((await handler(bad)).status, 400);
  const big = new Request("https://example.test", {
    method: "POST",
    headers: { Authorization: "Bearer x", "content-length": "99999" },
    body: "{}",
  });
  assertEquals((await handler(big)).status, 413);
});

Deno.test("prénom ou nom invalide, consentement absent : 400 sans toucher la base", async () => {
  const { handler, calls } = fixture();
  for (
    const body of [
      { ...BASE_BODY, firstName: "T", mode: "join", inviteCode: "ABCD2345" },
      { ...BASE_BODY, lastName: "", mode: "join", inviteCode: "ABCD2345" },
      {
        ...BASE_BODY,
        acceptedTermsVersion: "1999-01-01",
        mode: "join",
        inviteCode: "ABCD2345",
      },
      {
        ...BASE_BODY,
        ageConfirmation: "peut-etre",
        mode: "join",
        inviteCode: "ABCD2345",
      },
    ]
  ) {
    assertEquals((await status(handler, request(body))).status, 400);
  }
  assertEquals(calls, []);
});

Deno.test("rejoindre : code mal formé refusé ; créer : contrat du club obligatoire", async () => {
  const { handler, calls } = fixture();
  assertEquals(
    (await status(
      handler,
      request({ ...BASE_BODY, mode: "join", inviteCode: "abc" }),
    ))
      .status,
    400,
  );
  assertEquals(
    (await status(
      handler,
      request({ ...BASE_BODY, mode: "create", clubName: "Mon Club" }),
    )).status,
    400,
  );
  assertEquals(calls, []);
});

Deno.test("un compte qui a déjà un profil ne change pas de club", async () => {
  const { handler, calls } = fixture({ existingProfile: true });
  const result = await status(handler, request());
  assertEquals(result.status, 409);
  assertEquals(calls.filter((c) => c.updateUser || c.rpc), []);
});

Deno.test("trop de tentatives : 429 avec Retry-After, aucun club touché", async () => {
  const { handler, calls } = fixture({ rateAllowed: false });
  const response = await handler(request());
  assertEquals(response.status, 429);
  assertEquals(response.headers.get("Retry-After"), "3600");
  assertEquals(calls.filter((c) => c.updateUser), []);
});

Deno.test("code d'invitation inconnu : 404, le compte n'est pas rattaché", async () => {
  const { handler, calls } = fixture({ inviteClub: null });
  assertEquals((await status(handler, request())).status, 404);
  assertEquals(calls.filter((c) => c.updateUser), []);
});

Deno.test("code expiré ou épuisé : le message le dit, rien n'est rattaché", async () => {
  for (const [reason, expected] of [
    ["expired", "a expiré"],
    ["exhausted", "trop de fois"],
  ]) {
    const { handler, calls } = fixture({
      inviteClub: null,
      inviteFailureReason: reason,
    });
    const result = await status(handler, request());
    assertEquals(result.status, 404);
    assertEquals(String(result.body.error).includes(expected), true);
    assertEquals(calls.filter((c) => c.updateUser), []);
  }
});

Deno.test("rejoindre avec un code : compte en attente, club inscrit côté serveur", async () => {
  const { handler, calls } = fixture();
  const result = await status(
    handler,
    request({
      ...BASE_BODY,
      mode: "join",
      inviteCode: " abcd-2345 ",
      // Une tentative de choisir un autre club est ignorée.
      clubId: "club-pirate",
    }),
  );
  assertEquals(result.status, 200);
  assertEquals(result.body, {
    username: "thomasd",
    clubName: "FC Test",
    status: "pending",
  });
  const assign = calls.find((c) => c.updateUser) as any;
  assertEquals(assign.attrs.app_metadata, { club_id: "club-1" });
  assertEquals(calls.some((c) => c.rpc === "found_club"), false);
});

Deno.test("identifiant déjà pris au même instant : on passe au suivant", async () => {
  const { handler } = fixture({ takenUsernames: ["thomasd"] });
  const result = await status(handler, request());
  assertEquals(result.status, 200);
  assertEquals(result.body.username, "thomasd2");
});

Deno.test("créer un club : le créateur devient fondateur, compte actif", async () => {
  const { handler, calls } = fixture();
  const result = await status(
    handler,
    request({
      ...BASE_BODY,
      mode: "create",
      clubName: "  Mon   Club ",
      clubShortName: "MC",
      acceptedClubContractVersion: CURRENT_CLUB_CONTRACT_VERSION,
    }),
  );
  assertEquals(result.status, 200);
  assertEquals(result.body.status, "active");
  assertEquals(result.body.clubName, "Mon Club");
  const founder = calls.find((c) => c.rpc === "found_club") as any;
  assertEquals(founder.club, "club-new");
});

Deno.test("fondation du club en échec : club vide supprimé, compte détaché", async () => {
  const { handler, calls } = fixture({
    foundClubError: { message: "preuve non enregistrée" },
  });
  const result = await status(
    handler,
    request({
      ...BASE_BODY,
      mode: "create",
      clubName: "Mon Club",
      acceptedClubContractVersion: CURRENT_CLUB_CONTRACT_VERSION,
    }),
  );
  assertEquals(result.status, 400);
  assertEquals(calls.some((c) => c.rpc === "discard_empty_club"), true);
  // Le profil inachevé est retiré avant le club (sinon le 2e essai échoue).
  const order = calls.map((c) => c.rpc);
  assertEquals(order.includes("discard_unfinished_profile"), true);
  assertEquals(
    order.indexOf("discard_unfinished_profile") <
      order.indexOf("discard_empty_club"),
    true,
  );
  const resets = calls.filter((c) => c.updateUser) as any[];
  assertEquals(resets[resets.length - 1].attrs, {
    app_metadata: { club_id: null },
  });
});

Deno.test("configuration serveur absente : échec propre sans rattachement", async () => {
  const { handler, calls } = fixture({ env: {} });
  assertEquals((await status(handler, request())).status, 400);
  assertEquals(calls.filter((c) => c.updateUser), []);
});
