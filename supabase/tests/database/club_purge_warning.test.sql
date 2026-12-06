begin;

set local search_path = public, extensions, pg_catalog;
select plan(5);

-- Deux clubs suspendus : l'un à 20 jours de l'effacement (à prévenir),
-- l'autre à 2 ans (trop tôt).
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs select 'proche', (public.create_club('Club Proche', 'CPR', null, null, null, null)).id;
insert into test_clubs select 'loin', (public.create_club('Club Loin', 'CLO', null, null, null, null)).id;

update public.clubs set status = 'suspended' where id in (select id from test_clubs);
update public.club_subscriptions set auto_suspended_at =
  now() - private.unpaid_data_retention() + interval '20 days'
where club_id = (select id from test_clubs where label = 'proche');
update public.club_subscriptions set auto_suspended_at = now() - interval '1 year'
where club_id = (select id from test_clubs where label = 'loin');

-- Sans jeton interne (cas du banc de test), rien n'est noté.
select is(private.send_club_purge_warnings(), 0, 'sans envoi configuré, rien n''est noté');

select is(private.club_purge_notice(), interval '30 days', 'avertissement 30 jours avant');

select ok(
  exists (
    select 1 from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.id = (select id from test_clubs where label = 'proche')
      and sub.auto_suspended_at + private.unpaid_data_retention()
          <= now() + private.club_purge_notice()
  ),
  'le club proche entre dans la fenêtre d''avertissement'
);

select ok(
  not exists (
    select 1 from public.clubs club
    join public.club_subscriptions sub on sub.club_id = club.id
    where club.id = (select id from test_clubs where label = 'loin')
      and sub.auto_suspended_at + private.unpaid_data_retention()
          <= now() + private.club_purge_notice()
  ),
  'le club loin n''est pas encore concerné'
);

select ok(
  exists (select 1 from cron.job where jobname = 'club-purge-warnings'),
  'la tâche quotidienne est planifiée'
);

select * from finish();
rollback;
