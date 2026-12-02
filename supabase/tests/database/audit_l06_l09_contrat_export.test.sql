begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Audit L06 + L09 : contrat du club et export des données.
select ok(
  not has_function_privilege('anon', 'public.admin_export_club_data()', 'EXECUTE')
  and not has_function_privilege('anon', 'public.admin_accept_club_contract(text)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.admin_get_club_contract()', 'EXECUTE'),
  'un visiteur anonyme ne peut ni exporter ni accepter le contrat'
);

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', id from public.create_club('Club Contrat A', null, null, null, null, null);
insert into test_clubs
select 'b', id from public.create_club('Club Contrat B', null, null, null, null, null);

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.email, jsonb_build_object('first_name', v.first_name, 'last_name', 'Tests'),
       jsonb_build_object('club_id', club.id)
from (values
  ('1f000000-0000-0000-0000-00000000000a', 'admin-a-contrat@example.invalid', 'Admin', 'a'),
  ('1f000000-0000-0000-0000-00000000000c', 'joueur-a-contrat@example.invalid', 'Joueur', 'a'),
  ('1f000000-0000-0000-0000-00000000000b', 'admin-b-contrat@example.invalid', 'Admin', 'b')
) as v(id, email, first_name, label)
join test_clubs club on club.label = v.label;

update public.profiles
set status = 'active',
    role = case when first_name = 'Admin' then 'admin' else 'pronostiqueur' end
where id::text like '1f000000-%';

create function pg_temp.act_as(p_id text) returns void language sql as $$
  select set_config(
    'request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","aud":"authenticated"}', p_id),
    true
  );
$$;

-- Administrateur du club A
select pg_temp.act_as('1f000000-0000-0000-0000-00000000000a');
set local role authenticated;

select is(
  public.admin_get_club_contract() ->> 'accepted_version', null,
  'aucune acceptation enregistrée au départ'
);
select is(
  public.admin_accept_club_contract('2026-12-01') ->> 'accepted_version',
  '2026-12-01',
  'l’administrateur accepte la version courante du contrat'
);
select throws_ok(
  $$select public.admin_accept_club_contract('hier')$$,
  '22023', null, 'une version mal formée est refusée'
);
select ok(
  public.admin_export_club_data() ? 'matches'
  and public.admin_export_club_data() ? 'profiles'
  and not (public.admin_export_club_data() ? 'push_subscriptions'),
  'l’export contient les données du club et aucun jeton'
);
select is(
  jsonb_array_length(public.admin_export_club_data() -> 'profiles'), 2,
  'l’export ne contient que les membres du club A'
);

-- Simple membre
select pg_temp.act_as('1f000000-0000-0000-0000-00000000000c');
select throws_ok(
  $$select public.admin_export_club_data()$$,
  '42501', null, 'un simple membre ne peut pas exporter les données du club'
);
select throws_ok(
  $$select public.admin_accept_club_contract('2026-12-01')$$,
  '42501', null, 'un simple membre n’accepte pas le contrat du club'
);

-- Administrateur du club B : ne voit pas l'acceptation du club A
select pg_temp.act_as('1f000000-0000-0000-0000-00000000000b');
select is(
  public.admin_get_club_contract() ->> 'accepted_version', null,
  'l’acceptation d’un club ne fuit pas vers un autre club'
);

reset role;
select * from finish();
rollback;
