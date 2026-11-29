import { allowedOrigins, withCors } from "./cors.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(message ?? `Expected ${expected}, received ${actual}`);
  }
}

const env = (values: Record<string, string> = {}) => (name: string) =>
  values[name];
const ok = () =>
  new Response("{}", {
    headers: { "Access-Control-Allow-Origin": "*", "X-Test": "1" },
  });

Deno.test("CORS : l'application officielle est reconnue", () => {
  const origins = allowedOrigins(env());
  assertEquals(origins.has("https://app.petitfilet.fr"), true);
  assertEquals(origins.size, 1);
});

Deno.test("CORS : PUBLIC_APP_URL et ALLOWED_ORIGINS s'ajoutent, le reste est ignoré", () => {
  const origins = allowedOrigins(env({
    PUBLIC_APP_URL: "https://club.example/app/",
    ALLOWED_ORIGINS: "https://a.example, http://evil.example, pas une url,https://b.example/x",
  }));
  assertEquals(origins.has("https://club.example"), true);
  assertEquals(origins.has("https://a.example"), true);
  assertEquals(origins.has("https://b.example"), true);
  assertEquals(origins.has("http://evil.example"), false);
});

Deno.test("CORS : origine autorisée → l'origine exacte remplace l'étoile", async () => {
  const handler = withCors(ok, env());
  const res = await handler(
    new Request("https://f/x", {
      method: "POST",
      headers: { Origin: "https://app.petitfilet.fr" },
    }),
  );
  assertEquals(res.headers.get("access-control-allow-origin"), "https://app.petitfilet.fr");
  assertEquals(res.headers.get("vary"), "Origin");
  assertEquals(res.headers.get("x-test"), "1");
});

Deno.test("CORS : origine étrangère → 403 et la fonction ne s'exécute pas", async () => {
  let called = 0;
  const handler = withCors(() => {
    called++;
    return ok();
  }, env());
  for (const origin of ["https://evil.example", "null", "https://app.petitfilet.fr.evil.example"]) {
    for (const method of ["POST", "OPTIONS"]) {
      const res = await handler(
        new Request("https://f/x", { method, headers: { Origin: origin } }),
      );
      assertEquals(res.status, 403, `${method} ${origin}`);
      assertEquals(res.headers.get("access-control-allow-origin"), null);
    }
  }
  assertEquals(called, 0);
});

Deno.test("CORS : sans Origin (serveur à serveur) → inchangé", async () => {
  const handler = withCors(ok, env());
  const res = await handler(new Request("https://f/x", { method: "POST" }));
  assertEquals(res.status, 200);
});
