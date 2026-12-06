-- Audit S02 (étape 1) : signature interne horodatée qui couvre aussi le contenu.
--
-- Avant : la signature d'un appel interne ne couvrait que « fonction|club ».
-- Quelqu'un qui l'interceptait pouvait la rejouer sans limite de temps, avec un
-- contenu de son choix.
--
-- Maintenant, chaque appel porte aussi `x-push-signature-v2` : HMAC-SHA256 de
-- « fonction|club|heure|empreinte SHA-256 du contenu » (heure en secondes,
-- dans `x-push-timestamp`). Les fonctions serveur la refusent au-delà de 60 s
-- et si le contenu a changé.
--
-- Transition sans coupure : l'ancienne signature (`x-push-signature`) est
-- encore envoyée, le temps que les fonctions serveur à jour soient publiées
-- (elles le sont juste après les migrations). Une migration suivante la
-- retirera, et les fonctions serveur ne l'accepteront plus.

create or replace function private.internal_call_signature_v2(
  p_token text,
  p_function text,
  p_club text,
  p_timestamp bigint,
  p_body_sha256 text
) returns text
language sql immutable
set search_path to ''
as $$
  select encode(
    extensions.hmac(
      p_function || '|' || coalesce(p_club, '') || '|' || p_timestamp::text
        || '|' || p_body_sha256,
      p_token,
      'sha256'
    ),
    'hex'
  );
$$;

revoke all on function private.internal_call_signature_v2(text, text, text, bigint, text)
  from public, anon, authenticated;

create or replace function private.http_post(
  url text,
  body jsonb default '{}'::jsonb,
  params jsonb default '{}'::jsonb,
  headers jsonb default '{"Content-Type": "application/json"}'::jsonb,
  timeout_milliseconds integer default 5000
) returns bigint
language plpgsql security definer
set search_path to ''
as $$
declare
  v_headers jsonb := coalesce(headers, '{}'::jsonb);
  v_club uuid := private.current_club_id();
  v_function text;
  v_timestamp bigint := floor(extract(epoch from clock_timestamp()))::bigint;
begin
  -- Un en-tête déjà fourni par l'appelant est conservé tel quel.
  if v_club is not null and not (v_headers ? 'x-club-id') then
    v_headers := v_headers || jsonb_build_object('x-club-id', v_club::text);
  end if;

  if coalesce(v_headers ->> 'x-push-token', '') <> '' then
    v_function := substring(url from '/functions/v1/([A-Za-z0-9_-]+)');
    if v_function is not null then
      v_headers := v_headers || jsonb_build_object(
        'x-push-signature',
        private.internal_call_signature(
          v_headers ->> 'x-push-token',
          v_function,
          v_headers ->> 'x-club-id'
        ),
        'x-push-timestamp', v_timestamp::text,
        'x-push-signature-v2',
        private.internal_call_signature_v2(
          v_headers ->> 'x-push-token',
          v_function,
          v_headers ->> 'x-club-id',
          v_timestamp,
          -- Même texte que celui qu'envoie pg_net (vérifié par le test).
          encode(
            sha256(case when body is null then ''::bytea else convert_to(body::text, 'UTF8') end),
            'hex'
          )
        )
      );
    end if;
  end if;

  -- Le mot de passe brut ne part jamais, même vers une adresse inattendue.
  v_headers := v_headers - 'x-push-token';

  return net.http_post(
    url := url,
    body := body,
    params := params,
    headers := v_headers,
    timeout_milliseconds := timeout_milliseconds
  );
end;
$$;

revoke all on function private.http_post(text, jsonb, jsonb, jsonb, integer) from public;
grant execute on function private.http_post(text, jsonb, jsonb, jsonb, integer) to club_scope;
