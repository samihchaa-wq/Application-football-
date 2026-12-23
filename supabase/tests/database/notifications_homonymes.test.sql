begin;

set local search_path = public, extensions, pg_catalog;
select plan(6);

-- Une notification cite le nom complet quand un autre joueur actif de la
-- saison porte le même nom affiché, sinon le prénom ou le surnom seul.

insert into public.seasons(id, name, status)
values
  ('e2000000-0000-0000-0000-000000000001', '2301-2302', 'open'),
  ('e2000000-0000-0000-0000-000000000002', '2300-2301', 'archived');

insert into public.season_players(id, season_id, first_name, last_name, is_active)
values
  ('e4000000-0000-0000-0000-000000000001',
   'e2000000-0000-0000-0000-000000000001', 'Hugo', 'Martin', true),
  ('e4000000-0000-0000-0000-000000000002',
   'e2000000-0000-0000-0000-000000000001', 'hugo', 'Mercier', true),
  ('e4000000-0000-0000-0000-000000000003',
   'e2000000-0000-0000-0000-000000000001', 'Léo', 'Petit', true),
  ('e4000000-0000-0000-0000-000000000004',
   'e2000000-0000-0000-0000-000000000001', 'Karim', 'Benali', true),
  ('e4000000-0000-0000-0000-000000000005',
   'e2000000-0000-0000-0000-000000000001', 'Karim', 'Parti', false),
  ('e4000000-0000-0000-0000-000000000006',
   'e2000000-0000-0000-0000-000000000002', 'Léo', 'Ancien', true);

select is(
  private.season_player_label('e4000000-0000-0000-0000-000000000001'),
  'Hugo Martin',
  'deux Hugo dans la saison : le nom de famille les départage'
);
select is(
  private.season_player_label('e4000000-0000-0000-0000-000000000002'),
  'hugo Mercier',
  'la casse du prénom ne cache pas l’homonyme'
);
select is(
  private.season_player_label('e4000000-0000-0000-0000-000000000003'),
  'Léo',
  'un prénom unique dans la saison reste seul'
);
select is(
  private.season_player_label('e4000000-0000-0000-0000-000000000004'),
  'Karim',
  'un ancien joueur retiré de l’effectif ne compte pas comme homonyme'
);
select is(
  private.season_player_label('e4000000-0000-0000-0000-00000000ffff'),
  null::text,
  'une fiche inconnue ne donne aucun nom'
);
select ok(
  not has_function_privilege(
    'authenticated', 'private.season_player_label(uuid)', 'execute'
  ),
  'un compte connecté ne peut pas l’appeler directement'
);

select * from finish();
rollback;
