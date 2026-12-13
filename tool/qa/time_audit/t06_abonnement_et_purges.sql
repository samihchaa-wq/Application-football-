-- T06 : abonnement (essai, échéance, rappel, suspension) et purges, horloge simulée.
select set_config('app.club_id','',true) \g /dev/null
insert into public.clubs(id, name, short_name, invite_code) values ('c0ffee00-0000-4000-8000-000000000001','Club Test Horloge','CTH','CTH2TEST99X');
do $$
declare s record; a int; b int; st text; tr timestamptz := '2027-03-27 23:30:00+01'; ra int; rb int;
begin
  insert into public.club_subscriptions(club_id) values ('c0ffee00-0000-4000-8000-000000000001') on conflict do nothing;
  update public.club_subscriptions set status='trialing', trial_ends_at = tr, current_period_end = null, auto_suspended_at = null
   where club_id='c0ffee00-0000-4000-8000-000000000001';
  update public.clubs set is_demo = false where id='c0ffee00-0000-4000-8000-000000000001';
  -- suspension = fin d'essai + 7 jours exactement (28/03 : jour du passage à l'heure d'été)
  perform private.suspend_unpaid_clubs(tr + interval '7 days' - interval '1 second');
  select club.status into st from public.clubs club where id='c0ffee00-0000-4000-8000-000000000001';
  perform pg_temp.chk('T06a1','P3', st='active', 'pas de suspension 1 s avant fin d''essai + 7 j', 'statut='||st);
  perform private.suspend_unpaid_clubs(tr + interval '7 days');
  select club.status into st from public.clubs club where id='c0ffee00-0000-4000-8000-000000000001';
  perform pg_temp.chk('T06a','P3', st='suspended', 'suspension à fin d''essai + 7 j pile', 'statut='||st);
  b := private.suspend_unpaid_clubs(tr + interval '8 days');
  perform pg_temp.chk('T06b','P3', b=0, 'suspension : 2e passage ne refait rien', 'b='||b);
  -- purge : jamais avant 3 ans
  a := private.purge_expired_clubs(tr + interval '3 years' - interval '1 day');
  perform pg_temp.chk('T06c','P3', a=0 and exists(select 1 from public.clubs where id='c0ffee00-0000-4000-8000-000000000001'),
    'purge des données impayées : rien avant 3 ans', 'purgés='||a);
end $$;

-- T06d période « active » avec current_period_end au 29 février 2028 : échéance et rappel
do $$
declare due timestamptz; n int;
begin
  update public.clubs set status='active' where id='c0ffee00-0000-4000-8000-000000000001';
  update public.club_subscriptions set status='active', current_period_end='2028-02-29 10:00+01', auto_suspended_at=null
   where club_id='c0ffee00-0000-4000-8000-000000000001';
  due := private.club_suspension_due_at('active','2027-01-01+01','2028-02-29 10:00+01');
  perform pg_temp.chk('T06d','P3', due = '2028-03-07 10:00+01', 'échéance au 29 février 2028 + 7 j = 7 mars', due::text);
  -- période Stripe mensuelle : 31 janvier + 1 mois (le calcul est côté Stripe : on vérifie seulement l'arithmétique Postgres)
  perform pg_temp.chk('T06e','P3', (timestamptz '2028-01-31 12:00+01' + interval '1 month') = '2028-02-29 12:00+01',
    'Postgres : 31 janv. + 1 mois = 29 févr. 2028', ((timestamptz '2028-01-31 12:00+01' + interval '1 month'))::text);
end $$;

-- T06f rappel d'échéance (10 jours avant la fin de période) : envoyé une fois, pas de doublon si le cron repasse
do $$
declare ra int; rb int; rc int; tok int; n int;
begin
  select count(*) into tok from private.vault_secrets() where name='push_internal_token';
  if tok = 0 then
    perform vault.create_secret('audit-token','push_internal_token');
  end if;
  ra := private.send_subscription_due_reminders('2028-02-20 08:17+01');   -- fin de période le 29/02 = dans 9 j
  rb := private.send_subscription_due_reminders('2028-02-21 08:17+01');   -- cron du lendemain
  select count(*) into n from private.club_subscription_reminders where club_id='c0ffee00-0000-4000-8000-000000000001';
  perform pg_temp.chk('T06f','P3', ra >= 1 and rb = 0 and n = 1,
    'rappel d''échéance : un seul envoi par échéance, même si le cron repasse', '1er='||ra||' 2e='||rb||' lignes='||n);
end $$;

-- T06g purge nocturne exécutée deux fois de suite, club à purger
do $$
declare a int; b int;
begin
  update public.clubs set status='suspended' where id='c0ffee00-0000-4000-8000-000000000001';
  update public.club_subscriptions set auto_suspended_at = '2024-01-01+00' where club_id='c0ffee00-0000-4000-8000-000000000001';
  a := private.purge_expired_clubs('2027-06-01+00');
  b := private.purge_expired_clubs('2027-06-01+00');
  perform pg_temp.chk('T06g','P3', a=1 and b=0 and not exists(select 1 from public.clubs where id='c0ffee00-0000-4000-8000-000000000001'),
    'purge d''un club impayé > 3 ans : une fois, 2e passage sans effet', a||','||b);
end $$;
