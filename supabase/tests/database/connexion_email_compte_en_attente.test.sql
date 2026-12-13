begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Connexion par e-mail : un compte en attente doit être retrouvé (pour arriver
-- sur l'écran d'attente), sans qu'une adresse saisie par un tiers détourne la
-- connexion d'un autre. Transaction annulée.
create temporary table test_club on commit drop as
select * from public.create_club('Club Connexion Mail', null, null, null, null, null);

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.email,
       jsonb_build_object('first_name', v.first_name, 'last_name', 'Tests'),
       jsonb_build_object('club_id', (select id from test_club))
from (values
  ('2c000000-0000-0000-0000-000000000001', 'actif-login@example.invalid', 'Actif'),
  ('2c000000-0000-0000-0000-000000000002', 'attente-saisie@example.invalid', 'Saisie'),
  ('2c000000-0000-0000-0000-000000000003', 'attente-confirme@example.invalid', 'Confirme'),
  ('2c000000-0000-0000-0000-000000000004', 'double-un@example.invalid', 'Doubleun'),
  ('2c000000-0000-0000-0000-000000000005', 'double-deux@example.invalid', 'Doubledeux'),
  ('2c000000-0000-0000-0000-000000000006', 'archive-login@example.invalid', 'Archive')
) as v(id, email, first_name);

update public.profiles set status = 'active'
where id = '2c000000-0000-0000-0000-000000000001';
update public.profiles set status = 'pending'
where id in (
  '2c000000-0000-0000-0000-000000000002',
  '2c000000-0000-0000-0000-000000000003',
  '2c000000-0000-0000-0000-000000000004',
  '2c000000-0000-0000-0000-000000000005'
);

update public.profiles
set contact_email = 'actif@club.test', contact_email_confirmed_at = now()
where id = '2c000000-0000-0000-0000-000000000001';
update public.profiles
set contact_email = 'confirme@club.test', contact_email_confirmed_at = now()
where id = '2c000000-0000-0000-0000-000000000003';
update public.profiles set pending_contact_email = 'saisie@club.test'
where id = '2c000000-0000-0000-0000-000000000002';
update public.profiles set pending_contact_email = 'partage@club.test'
where id in (
  '2c000000-0000-0000-0000-000000000004',
  '2c000000-0000-0000-0000-000000000005'
);

select is(
  (select auth_email from public.profile_for_login_email('ACTIF@club.test')),
  'actif-login@example.invalid',
  'adresse confirmée d''un compte actif : retrouvée, casse ignorée'
);
select is(
  (select auth_email from public.profile_for_login_email('confirme@club.test')),
  'attente-confirme@example.invalid',
  'adresse confirmée d''un compte en attente : retrouvée'
);
select is(
  (select auth_email from public.profile_for_login_email('saisie@club.test')),
  'attente-saisie@example.invalid',
  'adresse seulement saisie d''un compte en attente : retrouvée'
);
select is(
  (select count(*) from public.profile_for_login_email('partage@club.test')),
  0::bigint,
  'adresse saisie par deux comptes en attente : aucun résultat'
);
select is(
  (select count(*) from public.profile_for_login_email('inconnue@club.test')),
  0::bigint,
  'adresse inconnue : aucun résultat'
);
select is(
  (select count(*) from public.profile_for_login_email(null)),
  0::bigint,
  'adresse vide : aucun résultat'
);

-- Une adresse seulement saisie ne détourne pas une adresse confirmée.
update public.profiles set pending_contact_email = 'actif@club.test'
where id = '2c000000-0000-0000-0000-000000000002';
select is(
  (select auth_email from public.profile_for_login_email('actif@club.test')),
  'actif-login@example.invalid',
  'l''adresse confirmée l''emporte sur la même adresse saisie par un tiers'
);

-- un compte archivé n'est jamais retrouvé, même avec une adresse confirmée.
update public.profiles
set contact_email = 'archive@club.test', contact_email_confirmed_at = now(),
    status = 'archived'
where id = '2c000000-0000-0000-0000-000000000006';
select is(
  (select count(*) from public.profile_for_login_email('archive@club.test')),
  0::bigint,
  'compte non actif et non en attente : non retrouvé'
);

-- La récupération de mot de passe reste réservée aux comptes actifs.
select is(
  (select count(*) from public.profile_for_recovery_email('confirme@club.test')),
  0::bigint,
  'la récupération de mot de passe ignore toujours les comptes en attente'
);

-- Droits : réservé à la clé de service.
select ok(
  not has_function_privilege('authenticated', 'public.profile_for_login_email(text)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.profile_for_login_email(text)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.profile_for_login_email(text)', 'EXECUTE'),
  'seule la clé de service appelle la recherche de connexion'
);

select * from finish();
rollback;
