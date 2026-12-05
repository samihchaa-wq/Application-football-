-- T04 : tâches planifiées (crons) exécutées avec une horloge simulée, deux fois de suite, et en échec.
-- Notifications réellement activées dans la transaction (annulée à la fin : aucun envoi réel).
update private.app_feature_flags set enabled = false where key = 'notifications_paused';
select pg_temp.fake_clock('public.push_prediction_j5_notifications()'::regprocedure);
create or replace function pg_temp.set_clock(t timestamptz) returns void language sql as $$ select set_config('fc.now', t::text, true) $$;

-- Préparation : match championnat le 2027-01-12 à 20:00 Paris, pronostics ouverts.
do $$
declare v_m uuid;
begin
  select id into v_m from public.matches where status='a_venir' limit 1;
  update public.matches set match_date = date '2027-01-12', match_time = time '20:00' where id = v_m;
  perform set_config('audit.match', v_m::text, true);
  delete from public.push_notification_log where match_id = v_m;
end $$;

-- T04a rappel J5 à 16:05 Paris : une seule fois, même si le cron passe 2 fois
do $$
declare v_m uuid := current_setting('audit.match')::uuid; a int; b int; n int;
begin
  perform pg_temp.set_clock('2027-01-12 16:05:00+01');
  a := public.push_prediction_j5_notifications();
  b := public.push_prediction_j5_notifications();
  select count(*) into n from public.push_notification_log where match_id=v_m and kind='prediction_j5';
  perform pg_temp.chk('T04a','P3', a=1 and b=0 and n=1, 'rappel pronostic 16:05 : envoyé une fois, pas de doublon au 2e passage',
    '1er='||a||' 2e='||b||' lignes='||n);
end $$;

-- T04b si le cron est en panne plus de 10 min à 16:00, le rappel est perdu définitivement
do $$
declare v_m uuid := current_setting('audit.match')::uuid; a int;
begin
  delete from public.push_notification_log where match_id=v_m;
  perform pg_temp.set_clock('2027-01-12 16:11:00+01');
  a := public.push_prediction_j5_notifications();
  perform pg_temp.chk('T04b','P3', a=1, 'rappel pronostic : rattrapé si le cron reprend à 16:11 (après 11 min de panne)',
    'envoyés='||a||' : fenêtre de rattrapage de 10 min seulement, passé ce délai le rappel est perdu sans trace');
end $$;

-- T04c jour de changement d'heure d'été (2027-03-28) : le rappel part bien à 16:05 heure locale, pas 1 h plus tard
do $$
declare v_m uuid := current_setting('audit.match')::uuid; a int; b int;
begin
  update public.matches set match_date = date '2027-03-28' where id = v_m;
  delete from public.push_notification_log where match_id=v_m;
  perform pg_temp.set_clock('2027-03-28 16:05:00+02');
  a := public.push_prediction_j5_notifications();
  delete from public.push_notification_log where match_id=v_m;
  perform pg_temp.set_clock('2027-03-28 16:05:00+01');   -- 17:05 locale : trop tard
  b := public.push_prediction_j5_notifications();
  perform pg_temp.chk('T04c','P3', a=1 and b=0, 'rappel pronostic le jour du passage à l''heure d''été', 'a 16:05 locale='||a||', a 17:05 locale='||b);
end $$;

-- T04d session de fuseau différent (serveur en heure de Los Angeles) : même résultat
do $$
declare v_m uuid := current_setting('audit.match')::uuid; a int;
begin
  set local timezone = 'America/Los_Angeles';
  delete from public.push_notification_log where match_id=v_m;
  perform pg_temp.set_clock('2027-03-28 16:05:00+02');
  a := public.push_prediction_j5_notifications();
  set local timezone = 'UTC';
  perform pg_temp.chk('T04d','P3', a=1, 'rappel pronostic avec un serveur réglé sur Los Angeles', 'envoyés='||a);
end $$;

-- T04e ouverture des disponibilités (cron minute) deux fois de suite
do $$
declare v_m uuid := current_setting('audit.match')::uuid; r1 jsonb; r2 jsonb; ev int;
begin
  update public.matches set match_date = date '2027-01-12' where id = v_m;
  update public.match_sport_workflows set availability_state='pending', availability_opened_at=null,
         availability_opens_at = '2027-01-06 12:00+01' where match_id = v_m;
  delete from public.sport_availability_notification_events where match_id = v_m;
  r1 := private.process_sport_availability_notifications('2027-01-06 12:00:30+01');
  r2 := private.process_sport_availability_notifications('2027-01-06 12:01:30+01');
  select count(*) into ev from public.sport_availability_notification_events where match_id=v_m and kind='availability_open';
  perform pg_temp.chk('T04e','P3', (r1->>'opened_workflows')::int=1 and (r2->>'notifications_created')::int=0 and ev=(r1->>'notifications_created')::int,
    'ouverture disponibilités à 12:00 : une fois, pas de doublon au 2e passage', r1::text||' puis '||r2::text||' événements='||ev);
  -- panne de 3 jours puis reprise : les gens reçoivent « ouvert » la veille du match ?
  update public.match_sport_workflows set availability_state='pending', availability_opened_at=null where match_id=v_m;
  delete from public.sport_availability_notification_events where match_id = v_m;
  r1 := private.process_sport_availability_notifications('2027-01-11 23:00+01');
  perform pg_temp.chk('T04f','P3', true, 'reprise après panne (info) : ouverture tardive rattrapée', r1::text);
  -- après le coup d'envoi : plus d'ouverture
  update public.match_sport_workflows set availability_state='pending', availability_opened_at=null where match_id=v_m;
  r1 := private.process_sport_availability_notifications('2027-01-12 20:30+01');
  perform pg_temp.chk('T04g','P3', (r1->>'opened_workflows')::int=0 and (r1->>'closed_workflows')::int=1,
    'après le coup d''envoi : le suivi se ferme, aucune notification', r1::text);
end $$;

-- T04h échec d'une tâche : run_for_each_club avale l'erreur (le cron se déclare « réussi »)
do $$
declare ok boolean := true; before_n int; after_n int;
begin
  select count(*) into before_n from private.payment_alerts;
  begin
    perform private.run_for_each_club('select 1/0');
  exception when others then ok := false;
  end;
  select count(*) into after_n from private.payment_alerts;
  perform pg_temp.chk('T04h','P2', not ok or after_n > before_n,
    'tâche planifiée qui échoue pour tous les clubs : erreur visible (cron en échec ou alerte)',
    'run_for_each_club termine sans erreur (cron.job_run_details = succeeded) et ne crée aucune alerte ; trace uniquement un WARNING dans les journaux Postgres');
end $$;

-- run_for_each_club vide le contexte club : on le remet pour la suite
select set_config('app.club_id', (select id::text from public.clubs where name='FC Démo'), true) \g /dev/null
-- T04i matchs « entre nous » : fin automatique à durée + 15 min, 2 passages
do $$
declare v_m uuid := current_setting('audit.match')::uuid; a int; b int; c int; st text;
begin
  update public.matches set match_type='entre_nous', status='a_venir', match_date=date '2026-11-20', match_time=time '20:00',
         planned_duration_minutes = 90 where id = v_m;
  a := private.finish_due_internal_matches('2026-11-20 21:44:59+01');
  b := private.finish_due_internal_matches('2026-11-20 21:45:00+01');
  c := private.finish_due_internal_matches('2026-11-20 21:50:00+01');
  select status into st from public.matches where id=v_m;
  perform pg_temp.chk('T04i','P3', a=0 and b=1 and c=0 and st='termine', 'match entre nous : clôturé à durée+15 min, une seule fois', a||','||b||','||c||' statut='||st);
end $$;
