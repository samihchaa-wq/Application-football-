-- Audit TA5 : rattrapage du rappel de pronostic porté de 10 à 60 minutes.
CREATE OR REPLACE FUNCTION public.push_prediction_j5_notifications()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_match record;
  v_sent integer := 0;
begin
  if private.is_feature_enabled('notifications_paused')
     or not private.club_module_enabled('predictions') then
    return 0;
  end if;

  -- Le cron tourne chaque minute. La fenêtre de 60 minutes ne sert qu'à
  -- rattraper une exécution manquée (cron en panne ou en retard) ; le journal
  -- push_notification_log empêche tout doublon, et jamais après la fermeture
  -- des pronostics (T-15).
  for v_match in
    select m.id
    from public.matches m
    where m.status = 'a_venir'
      and m.match_type <> 'entre_nous'
      and m.kickoff_at is not null
      and m.kickoff_at > now() - interval '1 day'
      and m.kickoff_at < now() + interval '2 days'
      and now() >= private.match_prediction_notification_at(m.kickoff_at)
      and now() < private.match_prediction_notification_at(m.kickoff_at)
        + interval '60 minutes'
      and now() < private.match_prediction_closes_at(m.kickoff_at)
      and (m.predictions_closed_at is null or now() < m.predictions_closed_at)
    order by m.kickoff_at
  loop
    insert into public.push_notification_log(match_id, kind, sent_at)
    values (v_match.id, 'prediction_j5', now())
    on conflict do nothing;
    if found then
      perform public.internal_push_notify('prediction_j5', v_match.id);
      v_sent := v_sent + 1;
    end if;
  end loop;
  return v_sent;
end;
$function$;
