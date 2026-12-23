-- Compte rendu validé par deux personnes en même temps (coach et admin).
--
-- La deuxième recevait « Cet élément existe déjà. », et quelques secondes plus
-- tard sa validation remplaçait en silence la version de la première, buteurs
-- compris. La validation passe désormais une personne à la fois, et l'appli
-- dit quelle version elle avait sous les yeux : si une autre a été enregistrée
-- entre-temps, rien n'est écrasé.
--
-- `p_known_version` est facultatif : une appli pas encore à jour n'envoie rien
-- et garde l'ancien comportement, sans l'erreur.

create function private.claim_match_sport_report(
  p_match_id uuid,
  p_known_version integer
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_version integer;
begin
  if not private.is_match_coach_or_admin(p_match_id) then
    raise exception 'Action réservée au coach ou à l’administrateur.' using errcode = '42501';
  end if;

  perform 1 from public.matches match where match.id = p_match_id for update;

  select finalization.version
  into v_version
  from public.match_sport_finalizations finalization
  where finalization.match_id = p_match_id;

  if p_known_version is not null
     and p_known_version <> coalesce(v_version, 0) then
    raise exception 'Ce compte rendu vient d’être validé par quelqu’un d’autre. Recharge la page pour voir sa version.'
      using errcode = 'PT409';
  end if;
end;
$function$;

alter function private.claim_match_sport_report(uuid, integer) owner to club_scope;
revoke all on function private.claim_match_sport_report(uuid, integer) from public, anon;
grant execute on function private.claim_match_sport_report(uuid, integer)
  to authenticated, service_role;

drop function public.admin_submit_match_sport_report(uuid, integer, integer, jsonb, jsonb, text);

create function public.admin_submit_match_sport_report(
  p_match_id uuid,
  p_score_as_grinta integer,
  p_score_adverse integer,
  p_lineup jsonb,
  p_goal_actions jsonb,
  p_reason text default null::text,
  p_known_version integer default null::integer
)
returns jsonb
language plpgsql
set search_path to ''
as $function$
declare
  v_result jsonb;
  v_vote_state public.sport_vote_state;
begin
  perform private.claim_match_sport_report(p_match_id, p_known_version);

  v_result := private.submit_match_sport_report(
    p_match_id, p_score_as_grinta, p_score_adverse, p_lineup, p_goal_actions, p_reason
  );

  select workflow.vote_state
  into v_vote_state
  from public.match_sport_workflows workflow
  where workflow.match_id = p_match_id;

  return v_result || jsonb_build_object('vote_state', v_vote_state);
end;
$function$;

alter function public.admin_submit_match_sport_report(uuid, integer, integer, jsonb, jsonb, text, integer)
  owner to club_scope;
revoke all on function public.admin_submit_match_sport_report(uuid, integer, integer, jsonb, jsonb, text, integer)
  from public, anon;
grant execute on function public.admin_submit_match_sport_report(uuid, integer, integer, jsonb, jsonb, text, integer)
  to authenticated, service_role;

comment on function public.admin_submit_match_sport_report(uuid, integer, integer, jsonb, jsonb, text, integer)
  is 'Valide ou corrige le compte rendu complet en une seule opération : effectif réel, faits du match, score et statistiques dérivées.';
