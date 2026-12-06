-- Audit S02 (étape 3) : retirer l'ancienne signature des appels internes.
--
-- Les fonctions serveur n'acceptent plus que `x-push-signature-v2` (horodatée,
-- liée au contenu, valable 60 s). L'ancienne `x-push-signature`, sans limite de
-- temps, n'est donc plus envoyée.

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
