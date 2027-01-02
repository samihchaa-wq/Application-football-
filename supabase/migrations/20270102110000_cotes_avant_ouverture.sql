-- Rattrapage unique des anciennes cotes extrêmes. Aucun changement de
-- barème. Laisser intact tout match déjà proposé aux pronostiqueurs.
do $repair$
declare
  previous_club text := current_setting('app.club_id', true);
  candidate record;
  expected jsonb;
begin
  -- Ne pas courir contre l'enregistrement d'un pronostic pendant la reprise.
  -- Si la table est occupée, abandonner la transaction au lieu d'attendre.
  lock table public.match_predictions in share mode nowait;
  for candidate in
    select m.id, m.club_id, m.opponent_id, m.match_date, m.kickoff_at
    from public.matches m
    join public.seasons s on s.id = m.season_id and s.club_id = m.club_id
    join public.match_odds o on o.match_id = m.id and o.club_id = m.club_id
    where m.status = 'a_venir' and s.status = 'open'
      and o.model_version = 'compact_history_v6'
      and m.opponent_id is not null and m.predictions_closed_at is null
      and m.result_validated_at is null and m.kickoff_at > now()
      and greatest(o.odds_victoire_as_grinta, o.odds_nul, o.odds_victoire_adverse) > 11.20
      and not exists (
        select 1 from public.match_predictions p
        where p.match_id = m.id and p.is_filled
      )
    order by m.club_id, m.id
    for update of m, o nowait
  loop
    perform set_config('app.club_id', candidate.club_id::text, true);
    if clock_timestamp() < private.match_predictions_open_at(candidate.id, candidate.kickoff_at)
       and clock_timestamp() < private.match_prediction_closes_at(candidate.kickoff_at)
    then
      expected := public.calculate_match_odds_v5(candidate.opponent_id, candidate.match_date);
      -- Ne pas modifier une autre formule ou les cotes personnalisées hors plage.
      if expected->>'model_version' = 'compact_history_v6'
         and greatest((expected->>'win')::numeric, (expected->>'draw')::numeric,
                      (expected->>'loss')::numeric) <= 11.20
      then
        perform public.upsert_match_odds_v4(candidate.id);
        if not exists (
          select 1 from public.match_odds o
          where o.match_id = candidate.id and o.club_id = candidate.club_id
            and o.odds_victoire_as_grinta = (expected->>'win')::numeric
            and o.odds_nul = (expected->>'draw')::numeric
            and o.odds_victoire_adverse = (expected->>'loss')::numeric
        ) then
          raise exception 'Recalcul des cotes non confirmé';
        end if;
      end if;
    end if;
  end loop;
  perform set_config('app.club_id', coalesce(previous_club, ''), true);
end;
$repair$;
