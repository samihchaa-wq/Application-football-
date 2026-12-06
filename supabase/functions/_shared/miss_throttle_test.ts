import { callerAddress, MissThrottle } from "./miss_throttle.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(message ?? `Expected ${expected}, received ${actual}`);
  }
}

Deno.test("frein : bloque après le quota, libère après la fenêtre", () => {
  const throttle = new MissThrottle(3, 1_000);
  for (let i = 0; i < 3; i++) {
    assertEquals(throttle.blocked("a", 100), false);
    throttle.record("a", 100);
  }
  assertEquals(throttle.blocked("a", 200), true);
  assertEquals(throttle.blocked("b", 200), false);
  assertEquals(throttle.blocked("a", 1_200), false);
});

Deno.test("frein : la mémoire reste bornée", () => {
  const throttle = new MissThrottle(1, 60_000, 10);
  for (let i = 0; i < 1_000; i++) throttle.record(`ip${i}`, 5);
  assertEquals(throttle.hits.size <= 10, true);
});

Deno.test("adresse de l'appelant : cf-connecting-ip d'abord", () => {
  const req = new Request("https://f/x", {
    headers: { "x-forwarded-for": "1.1.1.1, 2.2.2.2", "cf-connecting-ip": "9.9.9.9" },
  });
  assertEquals(callerAddress(req), "9.9.9.9");
  assertEquals(callerAddress(new Request("https://f/x")), "unknown");
});
