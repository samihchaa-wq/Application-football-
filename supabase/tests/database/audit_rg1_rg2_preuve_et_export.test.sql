begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- RG1 : la preuve d'acceptation survit au compte, 5 ans. RG2 : l'export
-- contient les faits sportifs du joueur.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club Preuve Alpha', 'CPA', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
values ('9a000000-0000-0000-0000-00000000000a', 'preuve-a@example.invalid',
  jsonb_build_object('first_name', 'Preuve', 'last_name', 'A'),
  jsonb_build_object('club_id', (select id from test_clubs where label = 'a')));
update public.profiles set status = 'active' where id = '9a000000-0000-0000-0000-00000000000a';

select set_config('app.club_id', (select id::text from test_clubs where label = 'a'), true);
insert into public.seasons (id, name, status) values ('9a000000-0000-0000-0000-0000000000f1', '2097-2098', 'open');
insert into public.players (id, display_name) values ('9a000000-0000-0000-0000-0000000000d1', 'Preuve A');
insert into public.season_players (id, season_id, first_name, last_name, is_active, player_id, profile_id)
values ('9a000000-0000-0000-0000-0000000000e1', '9a000000-0000-0000-0000-0000000000f1', 'Preuve', 'A', true,
        '9a000000-0000-0000-0000-0000000000d1', '9a000000-0000-0000-0000-00000000000a');
insert into public.player_aliases (player_id, alias) values ('9a000000-0000-0000-0000-0000000000d1', 'Pépé');
insert into public.season_player_kit_photos (season_player_id, brazil_url)
values ('9a000000-0000-0000-0000-0000000000e1', 'kits/maillot.png');
select set_config('app.club_id', '', true);

select set_config('request.jwt.claims',
  '{"sub":"9a000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select lives_ok($$select public.accept_terms('2026-12-07', '15_or_more')$$, 'acceptation enregistrée');
select ok(
  (public.export_my_data() -> 'season_player_kit_photos') is not null,
  'l''export contient les photos de maillot (fiche d''effectif)');
select ok(
  (public.export_my_data() -> 'player_aliases') is not null,
  'l''export contient les noms alternatifs');
reset role;

select is(
  (select count(*)::int from private.terms_acceptance_proof
   where user_hash = private.terms_proof_hash('9a000000-0000-0000-0000-00000000000a')
     and terms_version = '2026-12-07' and age_confirmation = '15_or_more'),
  1, 'une preuve est écrite à l''acceptation');

delete from auth.users where id = '9a000000-0000-0000-0000-00000000000a';
select is(
  (select count(*)::int from private.terms_acceptance_proof
   where user_hash = private.terms_proof_hash('9a000000-0000-0000-0000-00000000000a')
     and account_deleted_at is not null),
  1, 'la suppression du compte garde la preuve et la date de fin');

select is(private.purge_terms_proofs(now() + interval '4 years'), 0, 'avant 5 ans, la preuve reste');
select ok(private.purge_terms_proofs(now() + interval '5 years 1 day') >= 1, 'après 5 ans, elle est purgée');
select is(
  (select count(*)::int from private.terms_acceptance_proof
   where user_hash = private.terms_proof_hash('9a000000-0000-0000-0000-00000000000a')),
  0, 'plus de preuve après la purge');

select * from finish();
rollback;
