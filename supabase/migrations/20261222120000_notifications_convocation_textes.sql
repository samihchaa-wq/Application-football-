-- Notifications de convocation : le texte ne répète plus le titre.
--
-- « Tu es convoqué » / « Tu es convoqué pour le match… » et
-- « Tu passes en liste d'attente » / « Tu passes en liste d'attente pour… » :
-- le message redisait le titre. Il apporte maintenant une information
-- (place confirmée ; plus de place, avec la suite). Les titres ne changent
-- pas (des tests et des filtres s'appuient dessus).

CREATE OR REPLACE FUNCTION private.dispatch_convocation_push(p_match_id uuid, p_profile_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_token text;
  v_request_id bigint;
  v_title text := 'Tu es convoqué';
  v_body text;
  v_match record;
begin
  if p_profile_id is null
     or private.is_feature_enabled('notifications_paused') then
    return false;
  end if;

  select
    m.kickoff_at,
    nullif(btrim(o.name), '') as opponent_name
  into v_match
  from public.matches m
  left join public.opponents o on o.id = m.opponent_id
  where m.id = p_match_id;

  if not found or v_match.kickoff_at is null then
    return false;
  end if;

  v_body := case
    when v_match.opponent_name is null then format(
      'Ta place est confirmée pour le match entre nous du %s.',
      to_char(v_match.kickoff_at at time zone 'Europe/Paris', 'DD/MM')
    )
    else format(
      'Ta place est confirmée pour le match du %s contre %s.',
      to_char(v_match.kickoff_at at time zone 'Europe/Paris', 'DD/MM'),
      v_match.opponent_name
    )
  end;

  select secret.decrypted_secret
  into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return false;
  end if;

  select private.http_post(
    url := private.edge_function_url('send-push'),
    body := jsonb_build_object(
      'kind', 'custom',
      'log_kind', 'convocation_promoted',
      'match_id', p_match_id,
      'profile_ids', jsonb_build_array(p_profile_id),
      'title', v_title,
      'message', v_body,
      'url', 'matches/' || p_match_id || '/lineup?section=effectif'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  ) into v_request_id;

  return v_request_id is not null;
exception when others then
  return false;
end;
$function$;

CREATE OR REPLACE FUNCTION private.dispatch_waitlist_demotion_push(p_match_id uuid, p_profile_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_token text;
  v_request_id bigint;
  v_title text := 'Tu passes en liste d''attente';
  v_body text;
  v_match record;
begin
  if p_profile_id is null
     or private.is_feature_enabled('notifications_paused') then
    return false;
  end if;

  select
    m.kickoff_at,
    nullif(btrim(o.name), '') as opponent_name
  into v_match
  from public.matches m
  left join public.opponents o on o.id = m.opponent_id
  where m.id = p_match_id;

  if not found or v_match.kickoff_at is null then
    return false;
  end if;

  v_body := case
    when v_match.opponent_name is null then format(
      'Plus de place pour le match entre nous du %s. Tu es prévenu si une place se libère.',
      to_char(v_match.kickoff_at at time zone 'Europe/Paris', 'DD/MM')
    )
    else format(
      'Plus de place pour le match du %s contre %s. Tu es prévenu si une place se libère.',
      to_char(v_match.kickoff_at at time zone 'Europe/Paris', 'DD/MM'),
      v_match.opponent_name
    )
  end;

  select secret.decrypted_secret
  into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return false;
  end if;

  select private.http_post(
    url := private.edge_function_url('send-push'),
    body := jsonb_build_object(
      'kind', 'custom',
      'log_kind', 'convocation_demoted',
      'match_id', p_match_id,
      'profile_ids', jsonb_build_array(p_profile_id),
      'title', v_title,
      'message', v_body,
      'url', 'matches/' || p_match_id || '/lineup?section=effectif'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  ) into v_request_id;

  return v_request_id is not null;
exception when others then
  return false;
end;
$function$;
