-- D11 : la suppression d'un match n'était pas inscrite au journal des actions
-- d'administration : après coup, impossible de savoir qui avait supprimé quel
-- match. delete_match écrit maintenant l'entrée AVANT de supprimer ; le
-- journal conserve l'identité (match_id passe à NULL, le libellé « date —
-- adversaire » est figé par le déclencheur existant).

create or replace function public.delete_match(p_match_id uuid)
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_kickoff_at timestamptz;
  v_status text;
  v_actor uuid := (select private.uid());
begin
  if not public.is_match_staff() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_match_id is null then
    raise exception 'Match id is required' using errcode = '22023';
  end if;

  select match.kickoff_at, match.status
  into v_kickoff_at, v_status
  from public.matches match
  where match.id = p_match_id;

  if not found then
    raise exception 'Match not found' using errcode = 'P0002';
  end if;

  if v_kickoff_at is null or now() >= v_kickoff_at + interval '24 hours' then
    raise exception 'Un match ne peut être supprimé que jusqu’à 24 heures après son coup d’envoi.'
      using errcode = '22023';
  end if;

  insert into private.sport_admin_audit_log (
    match_id, action, actor_profile_id, reason, metadata
  ) values (
    p_match_id,
    'delete_match',
    v_actor,
    null,
    jsonb_build_object('kickoff_at', v_kickoff_at, 'status', v_status)
  );

  perform set_config('as_grinta.allow_postmatch_composition_write', 'on', true);
  perform set_config('as_grinta.allow_match_delete', 'on', true);

  delete from public.match_sport_goal_actions where match_id = p_match_id;
  delete from public.match_live_events where match_id = p_match_id;
  delete from public.match_live_sessions where match_id = p_match_id;
  delete from public.match_sport_motm_votes where match_id = p_match_id;
  delete from public.match_sport_motm_results where match_id = p_match_id;
  delete from public.match_man_of_match where match_id = p_match_id;
  delete from public.match_sport_motm_elections where match_id = p_match_id;
  delete from public.match_composition_entries where match_id = p_match_id;
  delete from public.match_composition_publications where match_id = p_match_id;
  delete from public.match_compositions where match_id = p_match_id;
  delete from public.match_sport_participant_events where match_id = p_match_id;
  delete from public.sport_availability_notification_events where match_id = p_match_id;
  delete from public.match_sport_finalization_versions where match_id = p_match_id;
  delete from public.match_sport_finalizations where match_id = p_match_id;
  delete from public.match_sport_participants where match_id = p_match_id;
  delete from public.match_sport_workflows where match_id = p_match_id;
  delete from public.match_attendance where match_id = p_match_id;
  delete from public.match_player_stats where match_id = p_match_id;
  delete from public.match_predictions where match_id = p_match_id;
  delete from public.match_odds where match_id = p_match_id;
  delete from public.push_delivery_log where match_id = p_match_id;
  delete from public.push_notification_log where match_id = p_match_id;

  delete from public.matches where id = p_match_id;
  return true;
end;
$$;

revoke all on function public.delete_match(uuid) from public;
grant execute on function public.delete_match(uuid) to authenticated, service_role;
