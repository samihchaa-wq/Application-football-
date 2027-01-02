import {
  fetchWeatherJson,
  geocodeWeatherAddress,
  geocodingQueries,
  isRetryableWeatherStatus,
  refreshMatchWeather,
} from "./weather_refresh.ts";

function assertEquals<T>(actual: T, expected: T, message?: string): void {
  if (!Object.is(actual, expected)) {
    throw new Error(
      message ?? `Expected ${String(expected)}, received ${String(actual)}`,
    );
  }
}

Deno.test("classe les erreurs météo temporaires comme relançables", () => {
  for (const status of [408, 425, 429, 500, 502, 503, 504]) {
    assertEquals(isRetryableWeatherStatus(status), true);
  }
  for (const status of [400, 401, 403, 404, 422]) {
    assertEquals(isRetryableWeatherStatus(status), false);
  }
});

Deno.test("relance une requête Open-Meteo temporairement indisponible", async () => {
  let calls = 0;
  const waits: number[] = [];

  const result = await fetchWeatherJson<{ ok: boolean }>(
    "https://example.invalid/weather",
    {
      fetcher: () => {
        calls += 1;
        if (calls === 1) {
          return Promise.resolve(new Response("{}", { status: 503 }));
        }
        return Promise.resolve(
          new Response('{"ok":true}', {
            status: 200,
            headers: { "content-type": "application/json" },
          }),
        );
      },
      sleep: (milliseconds) => {
        waits.push(milliseconds);
        return Promise.resolve();
      },
    },
  );

  assertEquals(result.ok, true);
  assertEquals(calls, 2);
  assertEquals(waits.length, 1);
});

Deno.test("ne relance pas un refus HTTP permanent", async () => {
  let calls = 0;
  let failed = false;

  try {
    await fetchWeatherJson(
      "https://example.invalid/weather",
      {
        fetcher: () => {
          calls += 1;
          return Promise.resolve(new Response("{}", { status: 400 }));
        },
        sleep: () => Promise.resolve(),
      },
    );
  } catch {
    failed = true;
  }

  assertEquals(failed, true);
  assertEquals(calls, 1);
});

Deno.test("priorise la ville extraite avant l'adresse de rue", () => {
  const queries = geocodingQueries(
    "223 Rue des Arts, 31670 Labège, France",
  );
  assertEquals(queries[0], "Labège");
  assertEquals(queries.includes("223 Rue des Arts, 31670 Labège, France"), false);
});

Deno.test("extrait la commune d'une adresse séparée par des tirets", () => {
  // Adresse réelle du club : Open-Meteo ne géocode pas les rues, et l'ancienne
  // extraction renvoyait « - Labège », qui ne correspond à aucun lieu.
  const queries = geocodingQueries(
    "Complexe Sportif de Toulouse INP - 223 Rue des Arts - 31670 - Labège",
  );
  assertEquals(queries[0], "Labège");
  assertEquals(queries[1], "31670 Labège");
  assertEquals(
    queries.includes(
      "Complexe Sportif de Toulouse INP - 223 Rue des Arts - 31670 - Labège",
    ),
    false,
  );
});

Deno.test("garde les tirets internes aux noms de commune", () => {
  const queries = geocodingQueries(
    "Rue du Stade - 31650 - Saint-Orens-de-Gameville",
  );
  assertEquals(queries[0], "Saint-Orens-de-Gameville");
});

Deno.test("ignore un numéro de rue à quatre chiffres", () => {
  const queries = geocodingQueries("1234 Route de Narbonne, 31000 Toulouse");
  assertEquals(queries[0], "Toulouse");
  assertEquals(queries[1], "31000 Toulouse");
});

Deno.test("ne renvoie aucune requête pour une adresse vide", () => {
  assertEquals(geocodingQueries("   ").length, 0);
});

Deno.test("continue le géocodage après l'échec d'une requête", async () => {
  let calls = 0;

  const location = await geocodeWeatherAddress(
    "223 Rue des Arts, 31670 Labège, France",
    {
      maxAttempts: 1,
      fetcher: () => {
        calls += 1;
        if (calls === 1) {
          return Promise.reject(new Error("temporary network failure"));
        }
        return Promise.resolve(
          new Response(
            JSON.stringify({
              results: [{ latitude: 43.52935, longitude: 1.52999 }],
            }),
            {
              status: 200,
              headers: { "content-type": "application/json" },
            },
          ),
        );
      },
      sleep: () => Promise.resolve(),
    },
  );

  assertEquals(calls, 2);
  assertEquals(location.latitude, 43.52935);
  assertEquals(location.longitude, 1.52999);
});

function geocodingResponse(results: unknown[]): Response {
  return new Response(JSON.stringify({ results }), {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}

Deno.test("cherche la commune en France avant le reste du monde", async () => {
  const requested: URL[] = [];

  const location = await geocodeWeatherAddress("Rue du Stade, 31670 Labège", {
    maxAttempts: 1,
    fetcher: (input) => {
      const url = new URL(String(input));
      requested.push(url);
      return Promise.resolve(
        geocodingResponse(
          url.searchParams.get("countryCode") === "FR"
            ? [{ latitude: 43.52935, longitude: 1.52999 }]
            : [{ latitude: 10, longitude: 10 }],
        ),
      );
    },
    sleep: () => Promise.resolve(),
  });

  assertEquals(requested.length, 1);
  assertEquals(requested[0].searchParams.get("name"), "Labège");
  assertEquals(requested[0].searchParams.get("countryCode"), "FR");
  assertEquals(location.latitude, 43.52935);
});

Deno.test("cherche sans filtre de pays si rien n'est trouvé en France", async () => {
  const requested: URL[] = [];

  const location = await geocodeWeatherAddress("Rue du Stade, 1000 Bruxelles", {
    maxAttempts: 1,
    fetcher: (input) => {
      const url = new URL(String(input));
      requested.push(url);
      return Promise.resolve(
        geocodingResponse(
          url.searchParams.has("countryCode")
            ? []
            : [{ latitude: 50.85045, longitude: 4.34878 }],
        ),
      );
    },
    sleep: () => Promise.resolve(),
  });

  const inFrance = requested.filter((url) =>
    url.searchParams.get("countryCode") === "FR"
  );
  const worldwide = requested.filter((url) =>
    !url.searchParams.has("countryCode")
  );
  // Toutes les recherches en France passent avant la première sans filtre.
  assertEquals(
    inFrance.length,
    geocodingQueries("Rue du Stade, 1000 Bruxelles").length,
  );
  assertEquals(requested.indexOf(worldwide[0]), inFrance.length);
  assertEquals(worldwide.length, 1);
  assertEquals(location.latitude, 50.85045);
});

Deno.test("ne relance pas la recherche mondiale quand Open-Meteo est en panne", async () => {
  let calls = 0;
  let failed = false;

  try {
    await geocodeWeatherAddress("Rue du Stade, 31670 Labège", {
      maxAttempts: 1,
      fetcher: () => {
        calls += 1;
        return Promise.reject(new Error("réseau indisponible"));
      },
      sleep: () => Promise.resolve(),
    });
  } catch {
    failed = true;
  }

  assertEquals(failed, true);
  assertEquals(calls, geocodingQueries("Rue du Stade, 31670 Labège").length);
});

/** Une prévision de 8 jours à partir du 23/12/2026, seule la température est connue. */
async function meteoEnregistree(kickoffAt: string) {
  const debut = Date.UTC(2026, 11, 23) / 1000;
  const heures = Array.from({ length: 8 * 24 }, (_, i) => debut + i * 3600);
  const inconnu = heures.map(() => null);
  const lignes: Record<string, unknown>[] = [];
  const base = {
    rpc: () =>
      Promise.resolve({
        data: [{
          match_id: "match",
          kickoff_at: kickoffAt,
          planned_duration_minutes: 90,
          resolved_address: "Labège",
          cached_latitude: 43.5,
          cached_longitude: 1.5,
          cached_geocoded_address: "Labège",
        }],
        error: null,
      }),
    from: () => ({
      upsert: (ligne: Record<string, unknown>) => {
        lignes.push(ligne);
        return Promise.resolve({ error: null });
      },
    }),
  };
  const fetchReel = globalThis.fetch;
  const erreurReelle = console.error;
  globalThis.fetch = () =>
    Promise.resolve(Response.json({
      timezone: "Europe/Paris",
      hourly: {
        time: heures,
        temperature_2m: heures.map((_, i) => i),
        apparent_temperature: inconnu,
        precipitation_probability: inconnu,
        weather_code: inconnu,
        relative_humidity_2m: inconnu,
        wind_speed_10m: inconnu,
        wind_gusts_10m: inconnu,
      },
    }));
  console.error = () => {};
  try {
    // deno-lint-ignore no-explicit-any
    return { resultat: await refreshMatchWeather(base as any, null, "fictive"), lignes };
  } finally {
    globalThis.fetch = fetchReel;
    console.error = erreurReelle;
  }
}

Deno.test("une mesure absente reste absente, elle ne devient pas zéro", async () => {
  const { lignes } = await meteoEnregistree("2026-12-24T14:00:00Z");
  assertEquals(lignes.length, 1);
  assertEquals(lignes[0].temperature, 38);
  for (
    const mesure of [
      "apparent_temperature",
      "precipitation_probability",
      "weather_code",
      "wind_speed",
      "wind_gusts",
      "humidity",
    ]
  ) assertEquals(lignes[0][mesure], null, mesure);
});

Deno.test("un match au-delà des prévisions n'affiche pas la météo d'un autre jour", async () => {
  const { resultat, lignes } = await meteoEnregistree("2027-01-04T14:00:00Z");
  assertEquals(lignes.length, 0);
  assertEquals(resultat.failed, 1);
});

Deno.test("sans configuration la météo ne lit aucun match", async () => {
  const result = await refreshMatchWeather({} as never, null, "  ");
  assertEquals(result.disabled, true);
});

Deno.test("la commune est recherchée sur le service client uniquement", async () => {
  let target = "";
  await geocodeWeatherAddress("Stade, 31000 Toulouse", {
    apiKey: "fictive",
    fetcher: (input) => {
      target = String(input);
      return Promise.resolve(geocodingResponse([{ latitude: 43.6, longitude: 1.4 }]));
    },
  });
  const url = new URL(target);
  assertEquals(url.hostname, "customer-geocoding-api.open-meteo.com");
  assertEquals(url.searchParams.get("apikey"), "fictive");
  assertEquals(url.searchParams.get("name"), "Toulouse");
});
