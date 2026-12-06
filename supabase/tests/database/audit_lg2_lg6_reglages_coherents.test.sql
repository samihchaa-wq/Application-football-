begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
insert into test_clubs
select 'a', (public.create_club('Club LG A', 'LGAAA', '#112233', '#FFFFFF', 'Europe/Paris', null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '4d000000-0000-0000-0000-00000000000a', 'lg-a@example.invalid',
  jsonb_build_object('first_name', 'Ada', 'last_name', 'Lg'),
  jsonb_build_object('club_id', id) from test_clubs where label = 'a';
update public.profiles set role = 'admin', status = 'active'
where id = '4d000000-0000-0000-0000-00000000000a';

select set_config('request.jwt.claims',
  '{"sub":"4d000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;

-- LG2 : plus de limite d'attente dans les réglages
select is(
  (select count(*)::int from jsonb_array_elements(public.get_club_rules()) r
   where r ->> 'key' like 'waitlist_cutoff%'),
  0, 'LG2 : les réglages « limite de la liste d’attente » ont disparu'
);
select throws_ok(
  $$select public.admin_set_club_rule('waitlist_cutoff_days', 2)$$,
  '22023', null, 'LG2 : la limite d’attente n’est plus modifiable'
);
reset role;
select is(
  private.waitlist_credit_cutoff('2030-05-10 18:00+00'),
  '2030-05-09 10:00+00'::timestamptz,
  'LG2 : la date interne reste J-1 à 12 h (Paris)'
);
set local role authenticated;

-- LG6 : barème 20 / 15 / 15 / 10 par défaut
select throws_ok(
  $$select public.admin_set_club_rule('prediction_points_exact', 10)$$,
  '22023', null, 'LG6 : « exact » ne peut pas passer sous « écart de buts »'
);
select throws_ok(
  $$select public.admin_set_club_rule('prediction_points_winner', 16)$$,
  '22023', null, 'LG6 : « vainqueur » ne peut pas dépasser « un des deux scores »'
);
select throws_ok(
  $$select public.admin_set_club_rule('prediction_points_goal_difference', 21)$$,
  '22023', null, 'LG6 : « écart de buts » ne peut pas dépasser « exact »'
);
select lives_ok(
  $$select public.admin_set_club_rule('prediction_points_exact', 30)$$,
  'LG6 : monter « exact » reste possible'
);
select lives_ok(
  $$select public.admin_set_club_rule('prediction_points_winner', 15)$$,
  'LG6 : égalité entre niveaux acceptée'
);
select lives_ok(
  $$select public.admin_set_club_rule('prediction_points_exact', null)$$,
  'LG6 : retour au défaut (20) cohérent avec 15 / 15 / 15'
);

select * from finish();
rollback;
