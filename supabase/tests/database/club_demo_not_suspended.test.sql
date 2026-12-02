begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Audit P04 : la suspension automatique ignore les clubs de démonstration.
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;

insert into test_clubs
select 'demo', (public.create_club('Club Demo Garde', 'DEMOGD', null, null, null, null)).id;
insert into test_clubs
select 'reel', (public.create_club('Club Reel Impaye', 'REELIMP', null, null, null, null)).id;

update public.clubs set is_demo = true
where id = (select id from test_clubs where label = 'demo');

-- Les deux clubs ont fini leur essai depuis 20 jours.
update public.club_subscriptions set trial_ends_at = now() - interval '20 days'
where club_id in (select id from test_clubs);

select is(
  (select is_demo from public.clubs where id = (select id from test_clubs where label = 'reel')),
  false,
  'un club ordinaire n''est pas marqué démo par défaut'
);
select is(private.suspend_unpaid_clubs(now()), 1,
  'seul le club ordinaire impayé est suspendu');
select is(
  (select status from public.clubs where id = (select id from test_clubs where label = 'demo')),
  'active',
  'le club de démonstration reste actif malgré l''échéance dépassée'
);
select is(
  (select status from public.clubs where id = (select id from test_clubs where label = 'reel')),
  'suspended',
  'le club ordinaire impayé est suspendu'
);
select is(
  (select auto_suspended_at is null from public.club_subscriptions
   where club_id = (select id from test_clubs where label = 'demo')),
  true,
  'aucune suspension automatique n''est enregistrée pour la démo'
);

select * from finish();
rollback;
