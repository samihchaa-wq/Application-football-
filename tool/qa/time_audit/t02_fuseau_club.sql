-- T02 : fuseau horaire. clubs.timezone existe (créable via create_club) et l'appli mobile s'en sert
-- (ClubTime.use(club.timezone)), mais le serveur écrit 'Europe/Paris' en dur.
select pg_temp.chk('T02a','P2',
  (select count(*) from pg_proc where pronamespace::regnamespace::text in ('public','private')
     and prosrc ~ 'clubs?\.timezone|club_timezone') > 0,
  'le serveur utilise clubs.timezone quelque part',
  (select count(*) from pg_proc where pronamespace::regnamespace::text in ('public','private')
     and prosrc like '%Europe/Paris%')||' fonctions SQL écrivent Europe/Paris en dur, 0 lisent clubs.timezone');

-- Un club à Montréal saisit un match à 20:00 (heure de son téléphone).
update public.clubs set timezone = 'America/Montreal' where id = private.current_club_id();
do $$
declare v_m uuid; v_k timestamptz;
begin
  select id into v_m from public.matches where status='a_venir' limit 1;
  update public.matches set match_date = date '2027-02-10', match_time = time '20:00' where id = v_m;
  select kickoff_at into v_k from public.matches where id = v_m;
  perform pg_temp.chk('T02b','P2',
    (v_k at time zone 'America/Montreal') = timestamp '2027-02-10 20:00',
    'club timezone=Montréal : match saisi à 20:00 = coup d''envoi 20:00 heure du club',
    'kickoff_at='||v_k||' soit '||to_char(v_k at time zone 'America/Montreal','HH24:MI')||' à Montréal (décalage de '||
      round(extract(epoch from (timestamp '2027-02-10 20:00' at time zone 'America/Montreal') - v_k)/3600)||' h)');
  -- ouverture des réponses : 12 h Paris = 6 h à Montréal
  perform pg_temp.chk('T02c','P2',
    extract(hour from private.match_features_open_at(v_k) at time zone 'America/Montreal') = 12,
    'club timezone=Montréal : ouverture J-6 à 12 h heure du club',
    'ouvre à '||to_char(private.match_features_open_at(v_k) at time zone 'America/Montreal','HH24:MI')||' heure du club');
end $$;
update public.clubs set timezone = 'Europe/Paris' where id = private.current_club_id();

-- Fuseau du serveur / de la session différent : le résultat ne doit pas changer.
do $$
declare a timestamptz; b timestamptz; c timestamptz;
begin
  set local timezone = 'UTC';
  a := (select private.match_features_open_at('2027-03-28 18:00+00'));
  set local timezone = 'Pacific/Auckland';
  b := (select private.match_features_open_at('2027-03-28 18:00+00'));
  set local timezone = 'America/Los_Angeles';
  c := (select ((date '2027-03-28' + time '20:00') at time zone 'Europe/Paris'));
  perform pg_temp.chk('T02d','P3', a = b, 'fuseau de la session (UTC / Auckland) sans effet sur l''ouverture', a||' vs '||b);
  perform pg_temp.chk('T02e','P3', c = '2027-03-28 18:00+00'::timestamptz, 'fuseau de la session sans effet sur kickoff_at', c::text);
  set local timezone = 'UTC';
end $$;
