begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Trois comptes : un coach, un administrateur, un joueur.
insert into auth.users(id, email, raw_user_meta_data) values
('5b000000-0000-0000-0000-000000000001','pilote-coach@example.invalid','{"first_name":"Coach","last_name":"Pilote"}'::jsonb),
('5b000000-0000-0000-0000-000000000002','pilote-admin@example.invalid','{"first_name":"Admin","last_name":"Pilote"}'::jsonb),
('5b000000-0000-0000-0000-000000000003','pilote-joueur@example.invalid','{"first_name":"Joueur","last_name":"Pilote"}'::jsonb);

update public.profiles
set role = case when id = '5b000000-0000-0000-0000-000000000002' then 'admin' else 'pronostiqueur' end,
    status = 'active', updated_at = now()
where id in ('5b000000-0000-0000-0000-000000000001','5b000000-0000-0000-0000-000000000002','5b000000-0000-0000-0000-000000000003');

insert into public.seasons(id,name,status)
values ('5b200000-0000-0000-0000-000000000001','2106-2107','open');
insert into public.season_players(id,season_id,first_name,last_name,is_goalkeeper,is_active,is_coach,profile_id)
values ('5b700000-0000-0000-0000-000000000001','5b200000-0000-0000-0000-000000000001','Coach','Pilote',false,true,true,'5b000000-0000-0000-0000-000000000001');
insert into public.matches(id,season_id,match_date,match_time,location,planned_duration_minutes,status,match_type,created_by)
values ('5b300000-0000-0000-0000-000000000001','5b200000-0000-0000-0000-000000000001',current_date + 1,'20:00'::time,'domicile',90,'a_venir','amical','5b000000-0000-0000-0000-000000000002');

create or replace function pg_temp.can_pilot(p_profile uuid, p_mode integer)
returns boolean language plpgsql as $$
declare v boolean;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_profile, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  delete from private.club_rules
  where key = 'live_pilot_mode'
    and club_id = (select club_id from public.profiles where id = p_profile);
  insert into private.club_rules(club_id, key, value)
  select club_id, 'live_pilot_mode', p_mode from public.profiles where id = p_profile;
  select private.is_match_live_pilot_coach('5b300000-0000-0000-0000-000000000001') into v;
  return v;
end $$;

-- mode 0 : coach seulement
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000001', 0), true,  'mode 0 : le coach pilote');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000002', 0), false, 'mode 0 : l’administrateur ne pilote pas');
-- mode 1 : coach et administrateurs
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000001', 1), true,  'mode 1 : le coach pilote');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000002', 1), true,  'mode 1 : l’administrateur pilote');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000003', 1), false, 'mode 1 : le joueur ne pilote pas');
-- mode 2 : administrateurs seulement
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000001', 2), false, 'mode 2 : le coach ne pilote pas');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000002', 2), true,  'mode 2 : l’administrateur pilote');
-- mode 3 : coach et personnes choisies
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000001', 3), true,  'mode 3 : le coach pilote');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000003', 3), false, 'mode 3 : un joueur non choisi ne pilote pas');
select is(pg_temp.can_pilot('5b000000-0000-0000-0000-000000000002', 3), false, 'mode 3 : un administrateur non choisi ne pilote pas');

-- L'administrateur choisit le joueur : il pilote ensuite.
select set_config('request.jwt.claims',
  '{"sub":"5b000000-0000-0000-0000-000000000002","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select lives_ok(
  $$select public.admin_set_live_pilot_members(array['5b000000-0000-0000-0000-000000000003']::uuid[])$$,
  'l’administrateur enregistre la liste');
select is(
  public.admin_get_live_pilot_members(),
  array['5b000000-0000-0000-0000-000000000003']::uuid[],
  'la liste enregistrée est relue');

select set_config('request.jwt.claims',
  '{"sub":"5b000000-0000-0000-0000-000000000003","role":"authenticated","aud":"authenticated"}', true);
select throws_ok(
  $$select public.admin_set_live_pilot_members('{}'::uuid[])$$, '42501', null,
  'un joueur ne peut pas modifier la liste');
select is(public.can_pilot_match_live('5b300000-0000-0000-0000-000000000001'), true,
  'mode 3 : le joueur choisi pilote');

select * from finish();
rollback;
