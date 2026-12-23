begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Le même téléphone sert à deux comptes de deux clubs, sans déconnexion entre
-- les deux : les notifications suivent le dernier compte connecté.
create temporary table deux_clubs as
select n, (public.create_club('Club du téléphone ' || n, 'TEL' || n)).id as id
from generate_series(1, 2) n;
grant select on deux_clubs to authenticated;
do $prepare$
declare
  v_club record;
begin
  for v_club in select * from deux_clubs loop
    perform set_config('app.club_id', v_club.id::text, true);
    insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
    values (('7f91000' || v_club.n || '-0000-0000-0000-000000000001')::uuid,
      'telephone-' || v_club.n || '@example.invalid',
      jsonb_build_object('first_name', 'Joueur', 'last_name', 'Partage'),
      jsonb_build_object('club_id', v_club.id));
    update public.profiles set status = 'active'
    where id = ('7f91000' || v_club.n || '-0000-0000-0000-000000000001')::uuid;
  end loop;
  perform set_config('app.club_id', '', true);
end;
$prepare$;
create function pg_temp.connecte(p_no integer) returns void language sql as $function$
  select set_config('request.jwt.claims', format(
    '{"sub":"7f91000%s-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}',
    p_no), true);
$function$;

select pg_temp.connecte(1);
set local role authenticated;
select public.register_push_subscription('https://push.invalid/telephone', 'cle-1', 'auth-1');
select public.register_push_subscription('https://push.invalid/autre-telephone', 'cle-2', 'auth-2');
reset role;

select pg_temp.connecte(2);
set local role authenticated;
select lives_ok(
  $$select public.register_push_subscription('https://push.invalid/telephone', 'cle-1', 'auth-1')$$,
  'le compte de l’autre club enregistre ce téléphone');
reset role;

select results_eq(
  $$select subscription.endpoint, subscription.profile_id, subscription.club_id
    from public.push_subscriptions subscription
    where subscription.endpoint like 'https://push.invalid/%telephone' order by 1$$,
  $$select 'https://push.invalid/autre-telephone', '7f910001-0000-0000-0000-000000000001'::uuid,
      (select id from deux_clubs where n = 1)
    union all
    select 'https://push.invalid/telephone', '7f910002-0000-0000-0000-000000000001'::uuid,
      (select id from deux_clubs where n = 2)$$,
  'le téléphone est passé au second club, l’autre appareil du premier n’a pas bougé');

select ok(
  not has_function_privilege('authenticated', 'private.release_push_endpoint(text)', 'EXECUTE')
  and not has_function_privilege('anon', 'private.release_push_endpoint(text)', 'EXECUTE'),
  'aucun compte ne peut effacer directement le téléphone d’un autre');

select * from finish();
rollback;
