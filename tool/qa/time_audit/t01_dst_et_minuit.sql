-- T01 : changement d'heure, minuit, 29 février, passage d'année (fonctions pures de date)
-- T01a ouverture des réponses : toujours à features_open_hour heure de Paris, J-6, même autour des changements d'heure
with k as (
  select kick, private.match_features_open_at(kick) as o
  from unnest(array[
    '2027-03-28 20:00+02','2027-04-03 20:00+02','2027-04-02 11:00+02','2027-03-29 08:00+02',   -- passage à l'heure d'été
    '2027-10-31 15:00+01','2027-11-06 20:00+01','2027-11-05 09:00+01',                           -- passage à l'heure d'hiver
    '2028-02-29 20:00+01','2028-03-06 10:00+01','2027-01-02 19:00+01'                            -- 29 février, passage d'année
  ]::timestamptz[]) kick
)
select pg_temp.chk('T01a','P3',
  ((o at time zone 'Europe/Paris')::time = time '12:00'
   and (o at time zone 'Europe/Paris')::date = (kick at time zone 'Europe/Paris')::date - 6),
  'ouverture J-6 à 12 h Paris : '||kick, 'obtenu '||(o at time zone 'Europe/Paris'))
from k;

-- T01b balayage des 24 valeurs de features_open_hour autour des 2 changements d'heure
create temp table hour_scan(h int, day date, expected_hour int, got timestamptz, got_hour int) on commit drop;
do $$
declare h int; d date;
begin
  for h in 0..23 loop
    foreach d in array array['2027-03-28','2027-10-31']::date[] loop
      insert into private.club_rules(club_id, key, value)
        values (private.current_club_id(), 'features_open_hour', h)
        on conflict (club_id, key) do update set value = excluded.value;
      insert into hour_scan select h, d, h,
        private.match_features_open_at(((d + 6) + time '20:00') at time zone 'Europe/Paris'),
        extract(hour from private.match_features_open_at(((d + 6) + time '20:00') at time zone 'Europe/Paris') at time zone 'Europe/Paris')::int;
    end loop;
  end loop;
  delete from private.club_rules where key='features_open_hour' and club_id=private.current_club_id();
end $$;
select pg_temp.chk('T01b','P3', count(*)=0,
  'features_open_hour 0..23 : heure locale respectée les jours de changement d''heure',
  'heures décalées: '||coalesce(string_agg(day||' h='||h||' -> '||got_hour, ', '), 'aucune'))
from hour_scan where got_hour is distinct from expected_hour;

-- T01c match à minuit : le rappel de pronostic peut-il partir ?
create temp table midnight(mins int, kick timestamptz, notif timestamptz, closes timestamptz) on commit drop;
insert into midnight
select m, k, private.match_prediction_notification_at(k), private.match_prediction_closes_at(k)
from (select m, ((date '2027-01-12' + make_interval(mins => m)) at time zone 'Europe/Paris') k
      from generate_series(0, 120, 5) m) s;
select pg_temp.chk('T01c','P3', count(*)=0,
  'rappel de pronostic jamais envoyé pour un match entre 00:00 et 00:15 (rappel >= fermeture)',
  'coups d''envoi concernés: '||coalesce(string_agg(to_char(kick at time zone 'Europe/Paris','HH24:MI'), ' '),'aucun'))
from midnight where notif >= closes;
select pg_temp.chk('T01d','P3', count(*)=0,
  'rappel de pronostic à minuit pile (le téléphone sonne à 00:00) pour un match très tôt',
  'coups d''envoi concernés: '||coalesce(string_agg(to_char(kick at time zone 'Europe/Paris','HH24:MI'), ' '),'aucun'))
from midnight where notif < closes and (notif at time zone 'Europe/Paris')::time < time '06:00';
