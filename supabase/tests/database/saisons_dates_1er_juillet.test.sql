begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Les dates d'une saison se déduisent de son nom : 1er juillet → 30 juin.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club Dates Saison', 'CDS', null, null, null, null)).id;

select set_config('app.club_id', (select id::text from test_clubs where label = 'a'), true);
insert into public.seasons (id, name, status)
values ('9b000000-0000-0000-0000-0000000000f1', '2096-2097', 'open');
select set_config('app.club_id', '', true);

select is(
  (select starts_on from public.seasons where id = '9b000000-0000-0000-0000-0000000000f1'),
  date '2096-07-01', 'la saison commence le 1er juillet');
select is(
  (select ends_on from public.seasons where id = '9b000000-0000-0000-0000-0000000000f1'),
  date '2097-06-30', 'la saison finit le 30 juin');

select * from finish();
rollback;
