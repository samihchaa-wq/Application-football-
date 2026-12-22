begin;

-- Un joueur désigné coach après avoir répondu « présent » : il reste affiché,
-- rend sa place à la liste d'attente et quitte la composition publiée. Un
-- coach redevenu joueur ne fait pas dépasser la limite de l'effectif.

grant execute on function public.create_match_with_odds_and_sport_limit(uuid,uuid,date,time without time zone,text,numeric,numeric,numeric,integer) to authenticated;
grant execute on function public.admin_save_match_composition(uuid,text,jsonb,boolean,text) to authenticated;

set local search_path = public, extensions, pg_catalog;
select plan(15);

insert into auth.users (id, email, raw_user_meta_data)
select ('ca000000-0000-0000-0000-00000000000' || n)::uuid,
  'coach-apres-' || n || '@example.invalid',
  jsonb_build_object('first_name', prenom, 'last_name', 'Après')
from (values (1, 'Admin'), (2, 'Axel'), (3, 'Boris'), (4, 'Cyril')) t(n, prenom);
update public.profiles
set role = case when first_name = 'Admin' then 'admin' else 'pronostiqueur' end,
    status = 'active'
where id::text like 'ca000000-%';

insert into public.seasons (id, name, status)
values ('cb000000-0000-0000-0000-000000000001', '2093-2094', 'open');
insert into public.opponents (id, name)
values ('cc000000-0000-0000-0000-000000000001', 'Après FC');
insert into public.season_players (
  id, season_id, first_name, last_name, is_goalkeeper, is_active, position, profile_id
)
select ('cd000000-0000-0000-0000-00000000000' || n)::uuid,
  'cb000000-0000-0000-0000-000000000001', prenom, 'Après', false, true, n,
  ('ca000000-0000-0000-0000-00000000000' || n)::uuid
from (values (2, 'Axel'), (3, 'Boris'), (4, 'Cyril')) t(n, prenom);

update private.app_feature_flags set enabled = true where key = 'sports_management';

create function pg_temp.login(p_n integer) returns void language sql as $$
  select set_config('request.jwt.claims', format(
    '{"sub":"ca000000-0000-0000-0000-00000000000%s","role":"authenticated","aud":"authenticated"}', p_n
  ), true);
$$;
create function pg_temp.etat(p_n integer) returns text language sql as $$
  select participant.convocation_status::text
    || case when participant.is_eligible then '' else ' hors jeu' end
  from public.match_sport_participants participant
  where participant.match_id = current_setting('test.m')::uuid
    and participant.season_player_id =
      ('cd000000-0000-0000-0000-00000000000' || p_n)::uuid;
$$;
create function pg_temp.zone(p_n integer) returns text language sql as $$
  select entry ->> 'zone'
  from public.match_sport_participants participant
  left join lateral jsonb_array_elements(
    public.get_published_match_composition(participant.match_id) -> 'entries'
  ) entry on entry ->> 'participant_id' = participant.id::text
  where participant.match_id = current_setting('test.m')::uuid
    and participant.season_player_id =
      ('cd000000-0000-0000-0000-00000000000' || p_n)::uuid;
$$;

-- Deux places, trois présents dans l'ordre Axel, Boris, Cyril.
select pg_temp.login(1);
set local role authenticated;
select set_config('test.m', public.create_match_with_odds_and_sport_limit(
  'cb000000-0000-0000-0000-000000000001', 'cc000000-0000-0000-0000-000000000001',
  ((now() + interval '3 days') at time zone 'Europe/Paris')::date,
  ((now() + interval '3 days') at time zone 'Europe/Paris')::time,
  'domicile', 2.10, 3.20, 2.90, 2)::text, true);
reset role;
update public.match_sport_workflows
set availability_opens_at = now() - interval '1 hour', availability_state = 'open'
where match_id = current_setting('test.m')::uuid;
insert into private.club_rules (club_id, key, value)
select club_id, 'waitlist_mode', 1 from public.seasons
where id = 'cb000000-0000-0000-0000-000000000001'
on conflict (club_id, key) do update set value = 1;

do $$
begin
  for n in 2..4 loop
    perform pg_temp.login(n);
    perform public.set_my_match_availability(
      current_setting('test.m')::uuid, 'available', null);
    -- Même transaction, même heure : l'ordre d'arrivée est posé à la main.
    update public.match_sport_participants
    set availability_updated_at = now() + n * interval '1 second'
    where match_id = current_setting('test.m')::uuid
      and season_player_id = ('cd000000-0000-0000-0000-00000000000' || n)::uuid;
  end loop;
  perform pg_temp.login(1);
  perform private.recompute_match_convocations_internal(
    current_setting('test.m')::uuid, false);
end;
$$;
select is(
  pg_temp.etat(2) || ', ' || pg_temp.etat(3) || ', ' || pg_temp.etat(4),
  'convoked, convoked, not_convoked',
  'départ : deux convoqués, le dernier arrivé attend'
);

set local role authenticated;
select lives_ok($$
  select public.admin_save_match_composition(
    current_setting('test.m')::uuid, '4-2-1-3', (
      select jsonb_agg(jsonb_build_object(
        'participant_id', player ->> 'participant_id',
        'zone', case when player ->> 'convocation_status' = 'convoked'
          then 'field' else 'not_selected' end,
        'x', case when player ->> 'convocation_status' = 'convoked' then 0.5 end,
        'y', case when player ->> 'convocation_status' = 'convoked' then 0.5 end,
        'sort_order', 0))
      from jsonb_array_elements(
        public.admin_get_match_convocations(current_setting('test.m')::uuid) -> 'players'
      ) player
    ), true, null)
$$, 'composition enregistrée');
select lives_ok($$
  select public.admin_publish_match_composition(current_setting('test.m')::uuid, true, null)
$$, 'composition publiée');
reset role;
select is(pg_temp.zone(2), 'field', 'Axel est sur le terrain');

-- Axel, titulaire, tient le banc comme coach.
set local role authenticated;
select lives_ok($$
  update public.season_players set is_coach = true
  where id = 'cd000000-0000-0000-0000-000000000002'
$$, 'l’administrateur désigne Axel coach');
reset role;
select is(pg_temp.etat(2), 'convoked hors jeu',
  'le coach présent reste dans l’effectif, sans prendre une place');
select is(pg_temp.etat(4), 'convoked', 'sa place revient au joueur en attente');
select is(pg_temp.zone(2), 'not_selected', 'il quitte la composition publiée');
select is(pg_temp.zone(4), 'bench', 'le joueur monté apparaît sur le banc');
select ok(
  exists (
    select 1 from jsonb_array_elements(
      public.get_match_availability_board(current_setting('test.m')::uuid) -> 'players'
    ) player
    where player ->> 'season_player_id' = 'cd000000-0000-0000-0000-000000000002'
      and (player ->> 'is_coach')::boolean
      and player ->> 'convocation_status' = 'convoked'
  ),
  'les joueurs voient le coach dans l’effectif'
);

-- Il redevient joueur : la limite de deux tient toujours.
update public.season_players set is_coach = false
where id = 'cd000000-0000-0000-0000-000000000002';
select is(
  (select count(*)::integer from public.match_sport_participants
   where match_id = current_setting('test.m')::uuid
     and is_eligible and convocation_status = 'convoked'),
  2, 'redevenu joueur, il ne fait pas dépasser la limite'
);
select is(pg_temp.etat(2), 'convoked', 'premier arrivé, Axel retrouve sa place');
select is(pg_temp.etat(4), 'not_convoked', 'Cyril retourne en attente');

-- Dernier quart d'heure : l'effectif est figé, le coach apparaît quand même.
update public.matches set kickoff_at = now() + interval '10 minutes'
where id = current_setting('test.m')::uuid;
update public.season_players set is_coach = true
where id = 'cd000000-0000-0000-0000-000000000004';
select is(pg_temp.etat(4), 'convoked hors jeu',
  'désigné à dix minutes du match, le coach est dans l’effectif');
select is(pg_temp.etat(3), 'convoked', 'l’effectif figé ne bouge pas');

select * from finish();
rollback;
