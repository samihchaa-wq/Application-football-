begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Images : seules les adresses du stockage de l'appli passent.
select is(
  private.is_app_storage_url(
    'https://jvxkhgdopslctpcjrhzw.supabase.co/storage/v1/object/public/badge-images/a.png',
    'badge-images'),
  true, 'adresse du stockage de l’appli : acceptée');
select is(
  private.is_app_storage_url(
    'https://autre.example/storage/v1/object/public/badge-images/a.png',
    'badge-images'),
  false, 'autre domaine : refusé');
select is(
  private.is_app_storage_url(
    'https://jvxkhgdopslctpcjrhzw.supabase.co@autre.example/storage/v1/object/public/badge-images/a.png',
    'badge-images'),
  false, 'astuce avec « @ » : refusée');
select is(
  private.is_app_storage_url(
    'http://jvxkhgdopslctpcjrhzw.supabase.co/storage/v1/object/public/badge-images/a.png',
    'badge-images'),
  false, 'http sans chiffrement : refusé');
select is(
  private.is_app_storage_url(
    'https://jvxkhgdopslctpcjrhzw.supabase.co/storage/v1/object/public/app-assets/a.png',
    'badge-images'),
  false, 'autre seau de stockage : refusé');

-- Mot de passe provisoire : une connexion récente ne suffit pas.
insert into auth.users(id, email, raw_user_meta_data, updated_at, last_sign_in_at)
values (
  'c0de0000-0000-4000-8000-000000000001', 'pwd-door@example.invalid',
  '{"first_name":"Pwd","last_name":"Door"}'::jsonb, now(), now());
update public.profiles
set status = 'active', must_change_password = true
where id = 'c0de0000-0000-4000-8000-000000000001';

select set_config(
  'request.jwt.claims',
  '{"sub":"c0de0000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true);
set local role authenticated;

select throws_ok(
  $$select public.complete_password_change()$$, '42501',
  'Password change not detected',
  'mise à jour du compte simultanée à la connexion : refusée');

reset role;
update auth.users
set updated_at = now() + interval '5 seconds'
where id = 'c0de0000-0000-4000-8000-000000000001';
set local role authenticated;

select is(
  public.complete_password_change(), true,
  'mise à jour du compte après la connexion : acceptée');

select * from finish();
rollback;
