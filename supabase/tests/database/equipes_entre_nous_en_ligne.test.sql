begin;

-- Match entre nous : une fois en ligne, les équipes restent visibles quand un
-- joueur se désiste ou s'ajoute. Une feuille en préparation reste cachée.

set local search_path = public, extensions, pg_catalog;
select plan(12);

insert into auth.users (id, email, raw_user_meta_data)
select ('e1000000-0000-0000-0000-00000000000' || n)::uuid,
  'entre-nous-' || n || '@example.invalid',
  jsonb_build_object('first_name', prenom, 'last_name', 'Interne')
from (values (1, 'Admin'), (2, 'Axel'), (3, 'Boris'), (4, 'Cyril'), (5, 'Denis'))
  t(n, prenom);
update public.profiles
set role = case when first_name = 'Admin' then 'admin' else 'pronostiqueur' end,
    status = 'active'
where id::text like 'e1000000-%';

insert into public.seasons (id, name, status)
values ('e2000000-0000-0000-0000-000000000001', '2092-2093', 'open');
insert into public.season_players (
  id, season_id, first_name, last_name, is_goalkeeper, is_active, position, profile_id
)
select ('e3000000-0000-0000-0000-00000000000' || n)::uuid,
  'e2000000-0000-0000-0000-000000000001', prenom, 'Interne', false, true, n,
  ('e1000000-0000-0000-0000-00000000000' || n)::uuid
from (values (2, 'Axel'), (3, 'Boris'), (4, 'Cyril'), (5, 'Denis')) t(n, prenom);
update private.app_feature_flags set enabled = true where key = 'sports_management';

create function pg_temp.login(p_n integer) returns void language sql as $$
  select set_config('request.jwt.claims', format(
    '{"sub":"e1000000-0000-0000-0000-00000000000%s","role":"authenticated","aud":"authenticated"}', p_n
  ), true);
$$;
create function pg_temp.reponds(p_n integer, p_reponse text)
returns void language plpgsql as $$
begin
  perform pg_temp.login(p_n);
  perform public.set_my_match_availability(
    current_setting('test.m')::uuid, p_reponse, null);
end;
$$;
-- Ce que voit un joueur : « Prénom équipe poste », dans l'ordre des prénoms.
create function pg_temp.vu_par(p_n integer) returns text language plpgsql as $$
declare v jsonb;
begin
  perform pg_temp.login(p_n);
  v := public.get_internal_composition(current_setting('test.m')::uuid);
  return case when (v ->> 'online')::boolean then 'en ligne' else 'caché' end
    || ' : ' || coalesce((
      select string_agg(concat_ws(' ', e ->> 'display_name', e ->> 'team_no',
        e ->> 'slot_label'), ', ' order by e ->> 'display_name')
      from jsonb_array_elements(v -> 'entries') e), '');
end;
$$;
-- Équipe 1 : les p_premiers premiers convoqués ; les autres en équipe 2.
create function pg_temp.enregistre(p_premiers integer, p_terrain boolean)
returns void language plpgsql as $$
declare v_entries jsonb; v_code1 text; v_code2 text; v_total integer;
begin
  perform pg_temp.login(1);
  select count(*) into v_total from public.match_sport_participants
  where match_id = current_setting('test.m')::uuid
    and convocation_status = 'convoked';
  v_code1 := private.internal_default_formation_code(p_premiers);
  v_code2 := private.internal_default_formation_code(v_total - p_premiers);
  select jsonb_agg(jsonb_build_object(
    'participant_id', id, 'team_no', equipe,
    'zone', case when p_terrain then 'field' else 'available' end,
    'x', case when p_terrain then 0.5 end, 'y', case when p_terrain then 0.5 end,
    'slot_label', case when p_terrain then (private.internal_v4_formation_slots(
      case equipe when 1 then v_code1 else v_code2 end))[rang] end,
    'sort_order', rang))
  into v_entries
  from (
    select id, equipe, row_number() over (partition by equipe order by n)::integer as rang
    from (
      select participant.id, row_number() over (order by player.first_name) as n,
        case when row_number() over (order by player.first_name) <= p_premiers
          then 1 else 2 end as equipe
      from public.match_sport_participants participant
      join public.season_players player on player.id = participant.season_player_id
      where participant.match_id = current_setting('test.m')::uuid
        and participant.convocation_status = 'convoked'
    ) ordre
  ) places;
  if p_terrain then
    perform public.admin_save_internal_composition_v5(
      current_setting('test.m')::uuid, 'Rouges', 'Bleus', 'orange', 'blue',
      v_code1, v_code2, v_entries);
  else
    perform public.admin_save_internal_composition_v4(
      current_setting('test.m')::uuid, 'Rouges', 'Bleus', 'orange', 'blue',
      v_code1, v_code2, v_entries, false);
  end if;
end;
$$;

select pg_temp.login(1);
select set_config('test.m', public.create_internal_match(
  'e2000000-0000-0000-0000-000000000001',
  ((now() + interval '3 days') at time zone 'Europe/Paris')::date,
  ((now() + interval '3 days') at time zone 'Europe/Paris')::time,
  'Stade du test')::text, true);
update public.match_sport_workflows
set availability_opens_at = now() - interval '1 hour', availability_state = 'open'
where match_id = current_setting('test.m')::uuid;
select pg_temp.reponds(n, 'available') from generate_series(2, 4) n;

select is(pg_temp.vu_par(2), 'caché : Axel, Boris, Cyril', 'départ : rien en ligne');

select lives_ok('select pg_temp.enregistre(2, false)', 'répartition sur papier');
select is(pg_temp.vu_par(2), 'caché : Axel, Boris, Cyril',
  'le papier n’est pas montré aux joueurs');

select lives_ok('select pg_temp.enregistre(2, true)', 'mise en ligne');
select is(pg_temp.vu_par(2), 'en ligne : Axel 1 GB, Boris 1 MC, Cyril 2 GB',
  'les joueurs voient les deux équipes');

select pg_temp.reponds(3, 'absent');
select is(pg_temp.vu_par(2), 'en ligne : Axel 1 GB, Cyril 2 GB',
  'un désistement ne cache pas les équipes');

select pg_temp.reponds(5, 'available');
select is(pg_temp.vu_par(5), 'en ligne : Axel 1 GB, Cyril 2 GB, Denis',
  'un retardataire voit les équipes, sans y être encore placé');

select lives_ok('select pg_temp.enregistre(1, true)', 'l’admin refait les équipes');
select is(pg_temp.vu_par(5), 'en ligne : Axel 1 GB, Cyril 2 GB, Denis 2 MC',
  'le retardataire a sa place');

select lives_ok('select pg_temp.enregistre(2, false)', 'retour au papier');
select is(pg_temp.vu_par(2), 'caché : Axel, Cyril, Denis',
  'des équipes de nouveau en préparation sont cachées');

select pg_temp.login(1);
select public.admin_reset_internal_composition(current_setting('test.m')::uuid);
select is(pg_temp.vu_par(2), 'caché : Axel, Cyril, Denis',
  'après une remise à zéro, rien n’est en ligne');

select * from finish();
rollback;
