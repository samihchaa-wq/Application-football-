-- Compte supprimé : le joueur quitte aussi l'équipe.
--
-- Avant : la suppression effaçait le compte et renommait la fiche en « Ancien
-- joueur », mais la fiche restait active. Le club gardait un joueur fantôme
-- dans l'effectif, présent ou « sans réponse » sur tous les matchs à venir,
-- compté dans les relances et dans la liste d'attente.
-- Maintenant : la fiche sort de l'effectif, le joueur libère sa place sur les
-- matchs à venir comme lors d'un désistement (le suivant de la liste d'attente
-- peut monter). Les matchs joués et les statistiques ne bougent pas.

create or replace function private.withdraw_profile_from_team(p_profile_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_matches uuid[];
  v_match uuid;
begin
  select coalesce(array_agg(distinct match.id), '{}') into v_matches
  from public.season_players player
  join public.match_sport_participants participant
    on participant.season_player_id = player.id
  join public.matches match on match.id = participant.match_id
  where player.profile_id = p_profile_id
    and match.status = 'a_venir'
    and (match.kickoff_at is null or match.kickoff_at > now());

  -- Même ordre de verrous qu'une réponse de présence.
  perform private.lock_match_squads(variadic v_matches);

  update public.season_players player
  set is_active = false
  where player.profile_id = p_profile_id and player.is_active;

  delete from public.sport_waitlist_entries entry
  using public.season_players player
  where player.id = entry.season_player_id
    and player.profile_id = p_profile_id;

  -- Le coach s'affiche sur un match tant que sa ligne existe : elle disparaît.
  delete from public.match_sport_participants participant
  using public.season_players player
  where player.id = participant.season_player_id
    and player.profile_id = p_profile_id
    and player.is_coach
    and participant.match_id = any (v_matches);

  -- « Présent » devient « absent » au nom du joueur : les administrateurs qui
  -- ont choisi d'être prévenus des changements reçoivent leur notification.
  update public.match_sport_participants participant
  set availability_status = 'absent',
      availability_comment_private = null,
      availability_forced_by_unavailability = false,
      availability_updated_at = now(),
      availability_updated_by = p_profile_id,
      convocation_manual_override = false,
      is_eligible = false,
      updated_at = now()
  from public.season_players player
  where player.id = participant.season_player_id
    and player.profile_id = p_profile_id
    and participant.match_id = any (v_matches);

  foreach v_match in array v_matches loop
    perform private.recompute_match_convocations_internal(v_match, false);
  end loop;
end;
$function$;

alter function private.withdraw_profile_from_team(uuid) owner to club_scope;
revoke all on function private.withdraw_profile_from_team(uuid)
  from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION private.prepare_profile_for_hard_deletion(p_profile_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_player_id uuid;
begin
  if p_profile_id is null then
    raise exception 'Profile id is required' using errcode = '22023';
  end if;
  if p_profile_id = '00000000-0000-0000-0000-000000000001'::uuid then
    raise exception 'Technical profile cannot be deleted' using errcode = '22023';
  end if;
  -- Comptes de démonstration : partagés entre prospects, jamais supprimés
  -- depuis l'application (remis à neuf chaque nuit par le script de démo).
  if private.is_demo_profile(p_profile_id)
     and coalesce(current_setting('pf.demo_reset', true), '') <> 'on' then
    raise exception 'Les comptes de démonstration ne peuvent pas être supprimés.'
      using errcode = '42501';
  end if;

  -- Il quitte l'effectif et les matchs à venir, pendant que son nom et le lien
  -- vers sa fiche existent encore. Un échec ici ne doit jamais empêcher
  -- l'effacement du compte.
  begin
    perform private.withdraw_profile_from_team(p_profile_id);
  exception when others then
    raise warning 'Joueur non retiré des matchs à venir : % (%)', sqlerrm, sqlstate;
  end;

  -- Le joueur reste dans l'historique du club sous le nom « Ancien joueur »
  -- (politique de confidentialité), sa photo est effacée. Un échec ici ne
  -- doit jamais empêcher l'effacement du compte : l'éditeur peut alors
  -- anonymiser le joueur à la main (private.anonymize_player).
  for v_player_id in
    select distinct linked.player_id
    from (
      select profile.player_id from public.profiles profile
      where profile.id = p_profile_id and profile.player_id is not null
      union
      select season_player.player_id from public.season_players season_player
      where season_player.profile_id = p_profile_id
    ) linked
  loop
    begin
      perform private.rename_player_everywhere(v_player_id, 'anonymous');
      update public.season_players set photo_url = null
      where player_id = v_player_id and photo_url is not null;
    exception when others then
      raise warning 'Joueur % non anonymisé : % (%)', v_player_id, sqlerrm, sqlstate;
      -- Alerte « À faire » pour l'éditeur (anonymisation à la main). Elle
      -- ne doit jamais, à son tour, empêcher l'effacement du compte.
      begin
        insert into private.payment_alerts (kind, stripe_object_id, message)
        values (
          'anonymization_failed',
          'anonymize:' || v_player_id::text,
          left('Joueur ' || v_player_id::text || ' non anonymisé à la suppression du compte ('
            || sqlstate || '). À faire : select private.anonymize_player(''' || v_player_id::text
            || ''');', 500)
        )
        on conflict (stripe_object_id) do update
          set updated_at = now(), resolved_at = null, resolved_by = null;
      exception when others then
        raise warning 'Alerte anonymisation impossible pour % : %', v_player_id, sqlerrm;
      end;
    end;
  end loop;

  -- Données propres au compte : effacées.
  delete from public.sport_availability_notification_events
  where profile_id = p_profile_id;
  delete from public.match_sport_motm_votes
  where voter_profile_id = p_profile_id;

  -- Traces d'auteur : vidées (« compte supprimé »).
  perform set_config('as_grinta.allow_postmatch_composition_write', 'on', true);

  update private.sport_admin_audit_log set actor_profile_id = null
  where actor_profile_id = p_profile_id;
  update public.guest_players set created_by = null where created_by = p_profile_id;
  update public.guest_players set updated_by = null where updated_by = p_profile_id;
  update public.match_composition_publications set published_by = null
  where published_by = p_profile_id;
  update public.match_compositions set last_modified_by = null
  where last_modified_by = p_profile_id;
  update public.match_compositions set published_by = null
  where published_by = p_profile_id;
  update public.match_sport_finalization_versions set created_by = null
  where created_by = p_profile_id;
  update public.match_sport_finalizations set validated_by = null
  where validated_by = p_profile_id;
  update public.match_sport_finalizations set corrected_by = null
  where corrected_by = p_profile_id;
  update public.match_sport_workflows set created_by = null where created_by = p_profile_id;
  update public.match_sport_workflows set updated_by = null where updated_by = p_profile_id;
  update public.sport_waitlist_entries set created_by = null where created_by = p_profile_id;
  update public.sport_waitlist_entries set updated_by = null where updated_by = p_profile_id;
  update public.match_live_events set created_by = null where created_by = p_profile_id;
  update public.match_live_sessions set updated_by = null where updated_by = p_profile_id;
  update public.matches set created_by = null where created_by = p_profile_id;
end;
$function$;
