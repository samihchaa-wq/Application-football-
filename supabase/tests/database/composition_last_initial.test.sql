begin;

-- Ancienne(s) RPC retirée(s) aux comptes connectés par la migration
-- 20261125000000 (l'appli ne les appelle plus). Ce test exerce encore leur
-- logique interne : le droit est rendu le temps du test, annulé au rollback.
grant execute on function public.create_match_with_odds_and_sport_limit(uuid,uuid,date,time without time zone,text,numeric,numeric,numeric,integer) to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Sans photo de profil, l'application affiche des initiales. Le nom
-- d'affichage n'est qu'un prénom ou un surnom : deux joueurs prénommés Julien
-- auraient donc la même pastille. Les compositions envoient « last_initial »,
-- l'initiale du nom de famille, pour les départager.

insert into auth.users(id, email, raw_user_meta_data)
values
  (
    'd1000000-0000-0000-0000-000000000001',
    'initiale-admin@example.invalid',
    '{"first_name":"Admin"}'::jsonb
  ),
  (
    'd1000000-0000-0000-0000-000000000002',
    'initiale-cavel@example.invalid',
    '{"first_name":"Julien"}'::jsonb
  ),
  (
    'd1000000-0000-0000-0000-000000000003',
    'initiale-durand@example.invalid',
    '{"first_name":"Julien"}'::jsonb
  ),
  (
    'd1000000-0000-0000-0000-000000000004',
    'initiale-surnom@example.invalid',
    '{"first_name":"Milan"}'::jsonb
  );

update public.profiles
set role = case
      when id = 'd1000000-0000-0000-0000-000000000001' then 'admin'
      else 'pronostiqueur'
    end,
    status = 'active',
    surnom = case
      when id = 'd1000000-0000-0000-0000-000000000004' then 'Pipo'
      else surnom
    end,
    updated_at = now()
where id between
  'd1000000-0000-0000-0000-000000000001'
  and 'd1000000-0000-0000-0000-000000000004';

insert into public.seasons(id, name, status)
values ('d2000000-0000-0000-0000-000000000001', '2301-2302', 'open');

insert into public.opponents(id, name)
values ('d3000000-0000-0000-0000-000000000001', 'Initiale FC');

insert into public.season_players(
  id, season_id, first_name, last_name, is_goalkeeper,
  is_active, position, profile_id
)
values
  (
    'd4000000-0000-0000-0000-000000000001',
    'd2000000-0000-0000-0000-000000000001',
    'Julien', 'Cavel', false, true, 1,
    'd1000000-0000-0000-0000-000000000002'
  ),
  (
    'd4000000-0000-0000-0000-000000000002',
    'd2000000-0000-0000-0000-000000000001',
    'Julien', 'Durand', false, true, 2,
    'd1000000-0000-0000-0000-000000000003'
  ),
  (
    'd4000000-0000-0000-0000-000000000003',
    'd2000000-0000-0000-0000-000000000001',
    'Marius', 'Carrel', false, true, 3,
    'd1000000-0000-0000-0000-000000000004'
  ),
  (
    'd4000000-0000-0000-0000-000000000004',
    'd2000000-0000-0000-0000-000000000001',
    'Philippe', '', false, true, 4,
    null
  );

update private.app_feature_flags
set enabled = true,
    updated_at = now(),
    updated_by = 'd1000000-0000-0000-0000-000000000001'
where key = 'sports_management';

select set_config(
  'request.jwt.claims',
  '{"sub":"d1000000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
set local role authenticated;

select set_config(
  'test.initiale_match',
  public.create_match_with_odds_and_sport_limit(
    'd2000000-0000-0000-0000-000000000001',
    'd3000000-0000-0000-0000-000000000001',
    ((now() + interval '5 days') at time zone 'Europe/Paris')::date,
    ((now() + interval '5 days') at time zone 'Europe/Paris')::time,
    'domicile', 2.10, 3.20, 2.90, 4
  )::text,
  true
);

reset role;

create or replace function pg_temp.lineup_field(
  p_season_player uuid,
  p_key text
)
returns text
language sql
stable
as $function$
  select entry ->> p_key
  from jsonb_array_elements(
    private.match_sport_report_lineup(
      current_setting('test.initiale_match')::uuid
    ) -> 'entries'
  ) entry
  where entry ->> 'season_player_id' = p_season_player::text;
$function$;

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000001', 'display_name'),
  'Julien',
  'le nom affiché reste le prénom'
);

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000001', 'last_initial'),
  'C',
  'le premier Julien porte l’initiale de son nom'
);

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000002', 'last_initial'),
  'D',
  'le second Julien porte une initiale différente'
);

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000003', 'display_name'),
  'Pipo',
  'un joueur affiché sous son surnom garde son surnom'
);

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000003', 'last_initial'),
  'C',
  'le surnom n’empêche pas l’initiale du nom de famille'
);

select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000004', 'last_initial'),
  null,
  'sans nom de famille connu, aucune initiale n’est inventée'
);

-- « Karim Ba. » et « Karim Be. » : quand l'initiale ne suffit pas, l'application
-- a besoin du nom.
select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000002', 'last_name'),
  'Durand',
  'le nom de famille accompagne l’initiale'
);
select is(
  pg_temp.lineup_field('d4000000-0000-0000-0000-000000000004', 'last_name'),
  null,
  'sans nom de famille connu, aucun nom n’est inventé'
);
insert into public.match_compositions (match_id)
values (current_setting('test.initiale_match')::uuid)
on conflict (match_id) do nothing;
insert into public.match_composition_entries (match_id, participant_id, zone)
select participant.match_id, participant.id, 'bench'
from public.match_sport_participants participant
where participant.match_id = current_setting('test.initiale_match')::uuid
on conflict do nothing;
select is(
  (
    select entry ->> 'last_name'
    from jsonb_array_elements(private.composition_snapshot(
      current_setting('test.initiale_match')::uuid) -> 'entries') entry
    where entry ->> 'season_player_id' = 'd4000000-0000-0000-0000-000000000001'
  ),
  'Cavel',
  'la composition publiée porte le nom de famille'
);

-- Toutes les compositions envoyées à l'application portent la clé : sans elle,
-- un écran retomberait sur les deux premières lettres du prénom.
select is(
  (
    select count(*)
    from unnest(array[
      'private.composition_snapshot(uuid)',
      'private.get_published_match_composition(uuid)',
      'private.match_sport_report_lineup(uuid)',
      'private.match_sport_finalization_snapshot(uuid)',
      'private.get_match_live_add_player_options(uuid)',
      'public.get_internal_composition(uuid)'
    ]::text[]) expected(signature)
    join pg_proc procedure on procedure.oid = to_regprocedure(expected.signature)
    where procedure.prosrc like '%last_initial%'
  ),
  6::bigint,
  'chaque fonction de composition expose l’initiale du nom'
);
select is(
  (
    select count(*)
    from unnest(array[
      'private.composition_snapshot(uuid)',
      'private.get_published_match_composition(uuid)',
      'private.match_sport_report_lineup(uuid)',
      'private.match_sport_finalization_snapshot(uuid)',
      'private.get_match_live_add_player_options(uuid)',
      'public.get_internal_composition(uuid)',
      'private.get_historical_match_detail(uuid)'
    ]::text[]) expected(signature)
    join pg_proc procedure on procedure.oid = to_regprocedure(expected.signature)
    where procedure.prosrc like '%''last_name''%'
  ),
  7::bigint,
  'chaque liste de joueurs expose aussi le nom de famille'
);

-- Le plus court début de nom qui départage.
select is(
  (select string_agg(private.last_name_mark(mine, others), ' | ' order by rank)
   from (values
     (1, 'Benali', array['Bakri', 'Durand']),
     (2, 'Bakri', array['Benali', 'Durand']),
     (3, 'Durand', array['Benali', 'Bakri']),
     (4, 'Ben', array['Benali']),
     (5, 'benali', array['BEN']),
     (6, 'Petit', array['petit']),
     (7, 'Seul', array[]::text[]),
     (8, null, array['Durand'])
   ) as sample(rank, mine, others)),
  'Be. | Ba. | D. | Ben | Bena. | P. | S. | ',
  'le nom s’allonge jusqu’à départager deux homonymes'
);

-- Vote de fin d'année : Julien Cavel et Julien Cardin.
update public.profiles set last_name = 'Cavel'
where id = 'd1000000-0000-0000-0000-000000000002';
update public.profiles set last_name = 'Cardin'
where id = 'd1000000-0000-0000-0000-000000000003';
select set_config(
  'request.jwt.claims',
  '{"sub":"d1000000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
select is(
  (select array_agg(candidate.name order by candidate.name)
   from private.year_ceremony_candidates(2026, 'mvp') candidate
   where candidate.profile_id in (
     'd1000000-0000-0000-0000-000000000002',
     'd1000000-0000-0000-0000-000000000003'
   )),
  array['Julien Car.', 'Julien Cav.'],
  'le vote de fin d’année départage deux Julien C.'
);

-- Suppression d'un compte : plus rien du nom dans les compositions gardées.
select is(
  private.rename_player_in_jsonb(
    '{"entries":[{"season_player_id":"parti","display_name":"Karim","last_initial":"B","last_name":"Benali"},
                 {"season_player_id":"reste","display_name":"Karim","last_initial":"B","last_name":"Bakri"}]}'::jsonb,
    array['parti'], array['karim benali'], 'Ancien joueur', 'Ancien', 'joueur'
  ),
  '{"entries":[{"season_player_id":"parti","display_name":"Ancien joueur","last_initial":"J","last_name":"joueur"},
               {"season_player_id":"reste","display_name":"Karim","last_initial":"B","last_name":"Bakri"}]}'::jsonb,
  'un compte supprimé perd aussi son nom et son initiale, pas son homonyme'
);

select * from finish();
rollback;
