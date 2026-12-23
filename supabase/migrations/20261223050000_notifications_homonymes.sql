-- « À 14h07, Hugo est passé de présent à absent » : dans une équipe qui compte
-- deux Hugo, l'admin ne savait pas lequel. Même chose pour l'annonce de
-- l'Homme du match. Le nom de famille complète désormais le prénom (ou le
-- surnom) quand un autre joueur actif de la saison porte le même ; sinon rien
-- ne change.

create or replace function private.season_player_label(p_season_player_id uuid)
 returns text
 language sql
 stable security definer
 set search_path to ''
as $function$
  with target as (
    select player.id, player.season_id
    from public.season_players player
    where player.id = p_season_player_id
  ),
  squad as (
    select
      player.id,
      player.is_active,
      nullif(btrim(player.last_name), '') as last_name,
      coalesce(
        nullif(btrim(profile.surnom), ''),
        nullif(btrim(profile.first_name), ''),
        nullif(btrim(player.first_name), '')
      ) as label
    from target
    join public.season_players player on player.season_id = target.season_id
    left join public.profiles profile on profile.id = player.profile_id
  )
  select case
    when exists (
      select 1
      from squad other
      where other.id <> me.id
        and other.is_active
        and lower(other.label) = lower(me.label)
    ) then concat_ws(' ', me.label, me.last_name)
    else me.label
  end
  from squad me
  join target on target.id = me.id;
$function$;

revoke all on function private.season_player_label(uuid)
  from public, anon, authenticated, service_role;
-- Même propriétaire que les fonctions qui l'appellent : soumise aux règles de
-- club, elle ne lit pas l'effectif d'un autre club.
alter function private.season_player_label(uuid) owner to club_scope;

CREATE OR REPLACE FUNCTION private.notify_admin_player_availability_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_player_profile_id uuid;
  v_display_name text;
  v_admin_profile_ids uuid[];
  v_message text;
  v_token text;
  v_request_id bigint;
begin
  if old.availability_status is not distinct from new.availability_status
     or old.availability_status::text not in ('available', 'absent')
     or new.availability_status::text not in ('available', 'absent') then
    return new;
  end if;

  if new.season_player_id is null or new.availability_updated_by is null then
    return new;
  end if;

  select
    player.profile_id,
    coalesce(private.season_player_label(player.id), 'Un joueur')
  into v_player_profile_id, v_display_name
  from public.season_players player
  where player.id = new.season_player_id;

  if v_player_profile_id is null
     or v_player_profile_id is distinct from new.availability_updated_by
     or not exists (
       select 1
       from public.profiles actor
       where actor.id = v_player_profile_id
         and actor.status = 'active'
     ) then
    return new;
  end if;

  select array_agg(profile.id order by profile.id)
  into v_admin_profile_ids
  from public.profiles profile
  where profile.role = 'admin'
    and profile.status = 'active'
    and profile.notify_admin_availability_change;

  if v_admin_profile_ids is null or cardinality(v_admin_profile_ids) = 0 then
    return new;
  end if;

  v_message := private.admin_availability_change_message(
    v_display_name,
    old.availability_status::text,
    new.availability_status::text,
    coalesce(new.availability_updated_at, now())
  );
  if v_message is null then
    return new;
  end if;

  select secret.decrypted_secret
  into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';

  if v_token is null then
    return new;
  end if;

  select private.http_post(
    url := private.edge_function_url('send-push'),
    body := jsonb_build_object(
      'kind', 'custom',
      'profile_ids', to_jsonb(v_admin_profile_ids),
      'title', 'Changement de disponibilité',
      'message', v_message,
      'url', 'matches/' || new.match_id || '/lineup?section=effectif'
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-token', v_token
    ),
    timeout_milliseconds := 10000
  ) into v_request_id;

  return new;
exception when others then
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.match_motm_result_notification_payloads(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_election_state public.sport_vote_state;
  v_winner_names text;
  v_winner_count integer := 0;
  v_winner_profile_ids uuid[] := array[]::uuid[];
  v_general_profile_ids uuid[] := array[]::uuid[];
  v_general_title text;
  v_general_message text;
  v_winner_title text;
  v_winner_message text;
begin
  if not private.is_feature_enabled('sports_management') then
    return jsonb_build_object(
      'general_profile_ids', '[]'::jsonb,
      'winner_profile_ids', '[]'::jsonb
    );
  end if;

  select election.state
  into v_election_state
  from public.match_sport_motm_elections election
  where election.match_id = p_match_id;

  if v_election_state is distinct from 'closed'::public.sport_vote_state then
    return jsonb_build_object(
      'general_profile_ids', '[]'::jsonb,
      'winner_profile_ids', '[]'::jsonb
    );
  end if;

  select
    string_agg(winner.display_name, ', ' order by lower(winner.display_name)),
    count(*)::integer,
    coalesce(
      array_agg(distinct winner.profile_id)
        filter (where winner.profile_id is not null),
      array[]::uuid[]
    )
  into v_winner_names, v_winner_count, v_winner_profile_ids
  from (
    select
      case
        when guest.id is not null then
          btrim(concat_ws(' ', guest.first_name, guest.last_name)) || ' (Invité)'
        else coalesce(private.season_player_label(player.id), 'Joueur')
      end as display_name,
      profile.id as profile_id
    from public.match_sport_motm_results result
    join public.match_sport_participants participant
      on participant.id = result.participant_id
     and participant.match_id = result.match_id
    left join public.season_players player
      on player.id = participant.season_player_id
    left join public.profiles profile
      on profile.id = player.profile_id
     and profile.status = 'active'
     and profile.notify_motm_vote
    left join public.guest_players guest
      on guest.id = participant.guest_player_id
    where result.match_id = p_match_id
      and result.is_winner
  ) winner;

  -- Aucun gagnant (par exemple aucun vote) : aucun push de résultat.
  if v_winner_count = 0 then
    return jsonb_build_object(
      'general_profile_ids', '[]'::jsonb,
      'winner_profile_ids', '[]'::jsonb
    );
  end if;

  -- Même population que l'ouverture du vote : joueurs candidats avec compte
  -- actif et préférence HDM activée. Les élus sont retirés du groupe collectif.
  select coalesce(array_agg(distinct profile.id), array[]::uuid[])
  into v_general_profile_ids
  from private.match_motm_candidate_participants(p_match_id) candidate
  join public.match_sport_participants participant
    on participant.id = candidate.participant_id
  join public.season_players player
    on player.id = participant.season_player_id
  join public.profiles profile
    on profile.id = player.profile_id
  where profile.status = 'active'
    and profile.notify_motm_vote
    and not (profile.id = any(v_winner_profile_ids));

  if v_winner_count = 1 then
    v_general_title := 'Homme du match';
    v_general_message := format('%s est l’Homme du match !', v_winner_names);
    v_winner_title := 'Homme du match';
    v_winner_message := 'Bravo, tu es l’Homme du match !';
  else
    v_general_title := 'Co-Hommes du match';
    v_general_message := format(
      '%s sont les co-Hommes du match !',
      v_winner_names
    );
    v_winner_title := 'Co-Homme du match';
    v_winner_message := 'Bravo, tu es co-Homme du match !';
  end if;

  return jsonb_build_object(
    'general_profile_ids', to_jsonb(v_general_profile_ids),
    'winner_profile_ids', to_jsonb(v_winner_profile_ids),
    'general_title', v_general_title,
    'general_message', v_general_message,
    'winner_title', v_winner_title,
    'winner_message', v_winner_message
  );
end;
$function$;
