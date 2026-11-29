import { checkCaptcha } from "./captcha.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(message ?? `Expected ${expected}, received ${actual}`);
  }
}

const answer = (body: unknown, status = 200) =>
  (() => Promise.resolve(new Response(JSON.stringify(body), { status }))) as
    typeof fetch;

Deno.test("captcha : sans secret configuré, l'inscription n'est pas bloquée", async () => {
  assertEquals(await checkCaptcha(undefined, undefined, "1.2.3.4"), "disabled");
  assertEquals(await checkCaptcha(undefined, "", "1.2.3.4"), "disabled");
});

Deno.test("captcha : jeton absent, vide ou trop long refusé sans appeler Cloudflare", async () => {
  let calls = 0;
  const spy = (() => (calls++, Promise.resolve(new Response("{}")))) as typeof fetch;
  for (const token of [undefined, null, "", 12, "x".repeat(2_049)]) {
    assertEquals(await checkCaptcha(token, "secret", "1.2.3.4", spy), "missing");
  }
  assertEquals(calls, 0);
});

Deno.test("captcha : réponse Cloudflare success/échec/panne", async () => {
  assertEquals(await checkCaptcha("t", "s", "1.2.3.4", answer({ success: true })), "ok");
  assertEquals(await checkCaptcha("t", "s", "1.2.3.4", answer({ success: false })), "failed");
  assertEquals(await checkCaptcha("t", "s", "1.2.3.4", answer({ success: true }, 500)), "failed");
  const down = (() => Promise.reject(new Error("réseau"))) as typeof fetch;
  assertEquals(await checkCaptcha("t", "s", "1.2.3.4", down), "failed");
});

Deno.test("captcha : le secret et l'adresse partent en POST, jamais dans l'URL", async () => {
  let seen: { url: string; body: string } | null = null;
  const spy = ((url: string, init: RequestInit) => {
    seen = { url, body: String(init.body) };
    return Promise.resolve(new Response('{"success":true}'));
  }) as unknown as typeof fetch;
  await checkCaptcha("tok", "sec", "1.2.3.4", spy);
  const s = seen as unknown as { url: string; body: string };
  assertEquals(s.url.includes("sec"), false);
  assertEquals(s.body.includes("secret=sec"), true);
  assertEquals(s.body.includes("remoteip=1.2.3.4"), true);
});
