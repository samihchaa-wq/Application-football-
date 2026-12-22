-- Un événement du club ou un match passé, ajouté, modifié ou supprimé, prévient
-- les membres dont l'application est déjà ouverte.
begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

create temporary table avant (revision bigint) on commit drop;
create function pg_temp.revision() returns bigint language sql as $$
  select coalesce(max(revision), 0)
  from public.shared_data_change_signals
  where key = 'global' and club_id = private.current_club_id()
$$;
create function pg_temp.repere() returns void language sql as $$
  delete from avant;
  insert into avant select pg_temp.revision();
$$;
create function pg_temp.prevenus() returns boolean language sql as $$
  select pg_temp.revision() > (select revision from avant)
$$;

insert into public.seasons (id, name, status)
values ('ca100000-0000-0000-0000-000000000001', '2098-2099', 'archived');

insert into auth.users (id, email, raw_user_meta_data)
values ('ca100000-0000-0000-0000-000000000009', 'calendrier@example.invalid',
        '{"first_name":"Alice","last_name":"Calendrier"}'::jsonb);

select pg_temp.repere();
insert into public.club_events
  (id, season_id, title, starts_at, location, created_by)
values ('ca100000-0000-0000-0000-000000000002',
        'ca100000-0000-0000-0000-000000000001',
        'Repas de Noël', '2098-12-23 20:00+01', 'Club-house',
        'ca100000-0000-0000-0000-000000000009');
select ok(pg_temp.prevenus(), 'un événement créé prévient les membres');

select pg_temp.repere();
update public.club_events set starts_at = '2098-12-23 19:00+01'
where id = 'ca100000-0000-0000-0000-000000000002';
select ok(pg_temp.prevenus(), 'un événement déplacé prévient les membres');

select pg_temp.repere();
delete from public.club_events
where id = 'ca100000-0000-0000-0000-000000000002';
select ok(pg_temp.prevenus(), 'un événement supprimé prévient les membres');

insert into public.opponents (id, name)
values ('ca100000-0000-0000-0000-000000000003', 'AS Calendrier');
select pg_temp.repere();
insert into public.historical_match_scores
  (id, match_date, opponent_id, score_as_grinta, score_adverse)
values ('ca100000-0000-0000-0000-000000000004', date '2098-11-02',
        'ca100000-0000-0000-0000-000000000003', 2, 1);
select ok(pg_temp.prevenus(), 'un match passé ajouté prévient les membres');

select pg_temp.repere();
delete from public.historical_match_scores
where id = 'ca100000-0000-0000-0000-000000000004';
select ok(pg_temp.prevenus(), 'un match passé supprimé prévient les membres');

select * from finish();
rollback;
