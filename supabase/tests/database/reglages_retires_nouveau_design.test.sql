begin;


-- Ces essais partent de l'ancien design, où ces réglages comptent encore.
alter table public.clubs alter column nouveau_design set default false;
update public.clubs set nouveau_design = false where nouveau_design;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Le nouveau design garde 13 réglages sur 70 ; les autres sont une règle fixe
-- (docs/refonte/ecrans/reglages-club/decisions.md). Un club qui en avait changé
-- un avant de basculer ne doit pas garder sa valeur en cachette : il n'a plus
-- d'écran pour la voir ni la changer.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Réglages A', 'REGLA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Réglages B', 'REGLB', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', 'Test', 'last_name', v.label),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('7f000000-0000-0000-0000-00000000000a', 'Admin A', 'a'),
  ('7f000000-0000-0000-0000-00000000000b', 'Admin B', 'b')
) as v(id, label, club);
update public.profiles set status = 'active', role = 'admin' where id::text like '7f000000-%';
insert into public.seasons (id, club_id, name, status)
select v.id::uuid, (select id from test_clubs where label = v.club), '2301-2302', 'open'
from (values ('7f100000-0000-0000-0000-00000000000a', 'a'),
             ('7f100000-0000-0000-0000-00000000000b', 'b')) as v(id, club);
insert into public.opponents (id, club_id, name)
select v.id::uuid, (select id from test_clubs where label = v.club), 'Adversaire'
from (values ('7f200000-0000-0000-0000-00000000000a', 'a'),
             ('7f200000-0000-0000-0000-00000000000b', 'b')) as v(id, club);
select set_config('app.club_id', '', true);

create function pg_temp.deviens(p_club text) returns void language sql as $f$
  select set_config('request.jwt.claims', case when p_club is null then '' else
    json_build_object('sub', '7f000000-0000-0000-0000-00000000000' || p_club,
      'role', 'authenticated', 'aud', 'authenticated')::text end, true);
$f$;
-- Le traitement de fond d'un club : aucun compte, seulement le club.
create function pg_temp.dans(p_club text) returns void language sql as $f$
  select set_config('app.club_id',
    coalesce((select id::text from test_clubs where label = p_club), ''), true);
$f$;
-- Une règle telle que l'appli la reçoit.
create function pg_temp.lue(p_key text) returns integer language sql as $f$
  select (rule ->> 'value')::int from jsonb_array_elements(public.get_club_rules()) rule
  where rule ->> 'key' = p_key;
$f$;
create function pg_temp.cotes(p_match text) returns numeric[] language sql as $f$
  select array[odds_victoire_as_grinta, odds_nul, odds_victoire_adverse]
  from public.match_odds where match_id = current_setting(p_match)::uuid;
$f$;

-- ---------------------------------------------------------------------------
-- 1. Chaque réglage est rangé : encore réglable, ou règle fixe
-- ---------------------------------------------------------------------------
-- Ajouter une règle au catalogue fait échouer cet essai exprès : il faut
-- décider si le nouveau design la propose ou la fixe.
select set_eq(
  $$select key from private.club_rule_catalogue()
    where key <> all (private.new_design_fixed_rules())$$,
  array[
    'features_open_days', 'waitlist_mode', 'waitlist_priority_enabled',
    'match_duration_minutes', 'composition_video', 'live_pilot_mode',
    'motm_window_hours',
    -- Le récap et la cérémonie ont leur propre page.
    'wrapped_music', 'wrapped_stats_mask', 'year_wrapped_open_now',
    'year_ceremony_enabled', 'year_ceremony_days', 'year_ceremony_end_hour'
  ],
  'les réglages encore proposés par le nouveau design, et eux seuls, restent réglables'
);
select is(
  (select array_agg(key) from unnest(private.new_design_fixed_rules()) key
   where key not in (select key from private.club_rule_catalogue())),
  null,
  'une règle fixe existe bien dans le catalogue'
);
select is(
  (select array_agg(key order by key) from unnest(private.club_module_keys()) key
   where key <> all (private.new_design_fixed_modules())),
  array['badges', 'live_mode', 'man_of_the_match', 'predictions', 'season_wrapped'],
  'cinq fonctions restent à allumer ou à couper'
);

-- ---------------------------------------------------------------------------
-- 2. Deux clubs avec les mêmes réglages changés, dans l'ancien design
-- ---------------------------------------------------------------------------
select pg_temp.deviens('a');
set local role authenticated;
select set_config('test.match_a', public.admin_create_match_complete(
  '7f100000-0000-0000-0000-00000000000a', '7f200000-0000-0000-0000-00000000000a',
  ((now() + interval '10 days') at time zone 'Europe/Paris')::date, time '20:00',
  'domicile', 2, 3, 4, null, null, false, 'championnat', null)::text, true) is not null;
reset role;
select pg_temp.deviens('b');
set local role authenticated;
select set_config('test.match_b', public.admin_create_match_complete(
  '7f100000-0000-0000-0000-00000000000b', '7f200000-0000-0000-0000-00000000000b',
  ((now() + interval '10 days') at time zone 'Europe/Paris')::date, time '20:00',
  'domicile', 2, 3, 4, null, null, false, 'championnat', null)::text, true) is not null;
reset role;
select set_config('test.cotes', pg_temp.cotes('test.match_a')::text, true) is not null;

do $regle$
declare v_club text; v_rule record;
begin
  foreach v_club in array array['a', 'b'] loop
    perform pg_temp.deviens(v_club);
    set local role authenticated;
    for v_rule in select * from (values
      ('features_open_days', 3), ('features_open_hour', 18),
      ('motm_window_hours', 72), ('correction_window_hours', 48),
      ('prediction_close_minutes', 60), ('prediction_points_exact', 30),
      ('odds_mode', 1), ('motm_self_vote', 1), ('live_pause', 0),
      ('live_names_only', 1), ('notify_live_goals', 0), ('notify_badges', 0)
    ) as v(key, value) loop
      perform public.admin_set_club_rule(v_rule.key, v_rule.value);
    end loop;
    perform public.admin_set_club_module('statistics', false);
    perform public.admin_set_club_module('weather', false);
    perform public.admin_set_club_module('man_of_the_match', false);
    reset role;
  end loop;
  perform pg_temp.deviens(null);
end $regle$;

select pg_temp.dans('a');
select is(
  private.match_prediction_closes_at('2030-05-10 18:00+00'),
  '2030-05-10 17:00+00'::timestamptz,
  'ancien design : la fermeture des pronostics suit le réglage du club'
);
select is(pg_temp.cotes('test.match_a'), array[1.00, 1.00, 1.00]::numeric[],
  'ancien design : club sans cotes');
select is(private.club_module_enabled('weather'), false, 'ancien design : météo coupée');

-- ---------------------------------------------------------------------------
-- 3. Le club A passe au nouveau design
-- ---------------------------------------------------------------------------
select pg_temp.dans(null);
update public.clubs set nouveau_design = true
where id = (select id from test_clubs where label = 'a');

select pg_temp.dans('a');
select is(
  private.match_prediction_closes_at('2030-05-10 18:00+00'),
  '2030-05-10 17:45+00'::timestamptz,
  'les pronostics ferment 15 minutes avant'
);
select is(
  private.match_features_open_at('2030-05-10 18:00+00'),
  '2030-05-07 10:00+00'::timestamptz,
  'tout ouvre à midi, le nombre de jours reste celui du club'
);
select is(private.club_rule('correction_window_hours'), 24, 'un résultat se corrige pendant 24 heures');
select is(private.club_rule('prediction_points_exact'), 20, 'le score exact vaut le double de la cote');
select is(private.club_rule('motm_self_vote'), 0, 'personne ne vote pour soi');
select is(private.club_rule('motm_window_hours'), 72, 'la durée du vote reste celle du club');
select is(private.club_disabled_notification_kinds(), '{}'::text[], 'le club ne coupe plus aucune notification');
select lives_ok($$select private.require_club_feature('live_pause')$$, 'le direct a toutes ses commandes');
select is(pg_temp.cotes('test.match_a'), current_setting('test.cotes')::numeric[],
  'les cotes du match à venir sont recalculées automatiquement');
select is(private.club_module_enabled('statistics'), true, 'les statistiques sont toujours là');
select is(private.club_module_enabled('weather'), true, 'la météo est toujours là');
select is(private.club_module_enabled('man_of_the_match'), false, 'l’Homme du match reste coupé par le club');
select pg_temp.dans(null);

select pg_temp.deviens('a');
set local role authenticated;
select is(pg_temp.lue('prediction_close_minutes'), 15, 'l’appli reçoit la règle fixe');
select is(pg_temp.lue('live_names_only'), 0, 'l’appli montre les photos des joueurs');
select is(pg_temp.lue('features_open_days'), 3, 'l’appli reçoit le réglage gardé');
select is(
  public.get_club_modules() - array['badges', 'live_mode', 'predictions', 'season_wrapped'],
  '{"statistics": true, "weather": true, "man_of_the_match": false}'::jsonb,
  'l’appli reçoit les fonctions toujours là, et celle que le club a coupée'
);
reset role;
select pg_temp.deviens(null);

-- Le club B, resté dans l'ancien design, garde tout.
select pg_temp.dans('b');
select is(
  private.match_prediction_closes_at('2030-05-10 18:00+00'),
  '2030-05-10 17:00+00'::timestamptz,
  'le nouveau design du club A ne touche pas le club B'
);
select is(private.club_module_enabled('statistics'), false, 'les statistiques du club B restent coupées');
select is(pg_temp.cotes('test.match_b'), array[1.00, 1.00, 1.00]::numeric[], 'le club B reste sans cotes');
select pg_temp.dans(null);

-- ---------------------------------------------------------------------------
-- 4. Retour à l'ancien design : rien n'a été effacé
-- ---------------------------------------------------------------------------
update public.clubs set nouveau_design = false
where id = (select id from test_clubs where label = 'a');
select pg_temp.dans('a');
select is(
  private.match_prediction_closes_at('2030-05-10 18:00+00'),
  '2030-05-10 17:00+00'::timestamptz,
  'l’ancien design retrouve le réglage du club'
);
select is(private.club_disabled_notification_kinds(),
  array['badge_unlocked', 'live_goal_them', 'live_goal_us']::text[],
  'l’ancien design retrouve les notifications coupées');
select is(private.club_module_enabled('weather'), false, 'l’ancien design retrouve la météo coupée');
select is(pg_temp.cotes('test.match_a'), array[1.00, 1.00, 1.00]::numeric[],
  'l’ancien design retrouve le club sans cotes');
select pg_temp.dans(null);

-- ---------------------------------------------------------------------------
-- 5. Droits
-- ---------------------------------------------------------------------------
select is(
  (select count(*)::int
   from (values ('anon'), ('authenticated')) role(name),
     (values ('private.club_has_new_design()'), ('private.new_design_fixed_rules()'),
             ('private.new_design_fixed_modules()')) fn(name)
   where has_function_privilege(role.name, fn.name, 'execute')),
  0,
  'ces lectures internes ne s’appellent pas de l’extérieur'
);

select * from finish();
rollback;
