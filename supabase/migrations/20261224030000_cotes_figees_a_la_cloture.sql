-- Les cotes d'un match ne bougent plus une fois ses pronostics fermés.
--
-- Avant, elles étaient recalculées tant que son résultat n'était pas saisi :
-- valider le match du samedi changeait les cotes de celui du dimanche déjà
-- joué, donc les points de tous ceux qui avaient pronostiqué.
CREATE OR REPLACE FUNCTION public.upsert_match_odds_v4(p_match_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_match record;
  v_result jsonb;
begin
  select id, opponent_id, match_date, status, kickoff_at
  into v_match
  from public.matches
  where id = p_match_id;

  if not found or v_match.status <> 'a_venir' or v_match.opponent_id is null then
    return;
  end if;

  -- Pronostics fermés : la cote vue par ceux qui ont joué ne bouge plus.
  if now() >= private.match_prediction_closes_at(v_match.kickoff_at)
    and exists (select 1 from public.match_odds odds where odds.match_id = v_match.id)
  then
    return;
  end if;

  v_result := public.calculate_match_odds_v5(v_match.opponent_id, v_match.match_date);

  insert into public.match_odds(
    match_id, odds_victoire_as_grinta, odds_nul, odds_victoire_adverse,
    probability_win, probability_draw, probability_loss,
    model_version, computed_at
  ) values (
    v_match.id,
    (v_result->>'win')::numeric,
    (v_result->>'draw')::numeric,
    (v_result->>'loss')::numeric,
    (v_result->>'probability_win')::numeric,
    (v_result->>'probability_draw')::numeric,
    (v_result->>'probability_loss')::numeric,
    v_result->>'model_version',
    now()
  )
  on conflict (match_id) do update
  set odds_victoire_as_grinta = excluded.odds_victoire_as_grinta,
      odds_nul = excluded.odds_nul,
      odds_victoire_adverse = excluded.odds_victoire_adverse,
      probability_win = excluded.probability_win,
      probability_draw = excluded.probability_draw,
      probability_loss = excluded.probability_loss,
      expected_goals_as_grinta = null,
      expected_goals_adverse = null,
      confidence = null,
      model_version = excluded.model_version,
      computed_at = excluded.computed_at;
end;
$function$;
