import { createClient } from "npm:@supabase/supabase-js@2.95.0";

import { subscriptionsOf } from "./subscriptions.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(
      message ?? `Expected ${String(expected)}, received ${String(actual)}`,
    );
  }
}

// Même limite que le vrai serveur : une adresse trop longue est refusée.
// Sinon, un téléphone par profil demandé.
function serverWith(refused: string[] = []) {
  return createClient("http://localhost", "cle", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input) => {
        const url = String(input);
        if (url.length > 8000) {
          return Promise.resolve(new Response("URI too long", { status: 414 }));
        }
        const filter = new URL(url).searchParams.get("profile_id") ?? "";
        const ids = filter.slice("in.(".length, -1).split(",");
        if (ids.some((id) => refused.includes(id))) {
          return Promise.resolve(new Response("panne", { status: 503 }));
        }
        return Promise.resolve(Response.json(ids.map((id) => ({
          profile_id: id,
          endpoint: `https://push.example/${id}`,
          p256dh: "p",
          auth: "a",
        }))));
      },
    },
  });
}

const profiles = (count: number) =>
  Array.from({ length: count }, () => crypto.randomUUID());

Deno.test("un message à 450 membres atteint les 450", async () => {
  const ids = profiles(450);
  const rows = await subscriptionsOf(serverWith(), ids);
  assertEquals(rows.length, 450);
  assertEquals(new Set(rows.map((row) => row.profile_id)).size, 450);
});

Deno.test("personne à prévenir : aucune lecture", async () => {
  assertEquals((await subscriptionsOf(serverWith(), [])).length, 0);
});

Deno.test("un lot en panne ne prive pas les autres", async () => {
  const ids = profiles(250);
  const rows = await subscriptionsOf(serverWith([ids[120]]), ids);
  assertEquals(rows.length, 150);
});

Deno.test("seul le lot indisponible est relu, sans doublon", async () => {
  const ids = profiles(250);
  const reads: string[] = [];
  const client = createClient("http://localhost", "cle", {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input) => {
        const filter = new URL(String(input)).searchParams.get("profile_id")!;
        const batch = filter.slice(4, -1).split(",");
        reads.push(batch[0]);
        if (reads.length === 2) {
          return Promise.resolve(new Response("panne", { status: 503 }));
        }
        return Promise.resolve(Response.json(batch.map((profile_id) => ({
          profile_id, endpoint: "https://push.example/" + profile_id,
          p256dh: "p", auth: "a",
        }))));
      },
    },
  });
  const result = await subscriptionsOf(client, [...ids, ids[0]]);
  assertEquals(reads.join(), [ids[0], ids[100], ids[100], ids[200]].join());
  assertEquals(result.length, 250);
  assertEquals(new Set(result.map((row) => row.profile_id)).size, 250);
});
