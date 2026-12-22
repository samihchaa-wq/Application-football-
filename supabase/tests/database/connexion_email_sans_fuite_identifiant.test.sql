begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Connexion par e-mail : l'identifiant du compte n'est rendu qu'avec le bon mot
-- de passe (avant : rendu à n'importe qui connaissant l'adresse). Transaction
-- annulée.
create temporary table test_club on commit drop as
select * from public.create_club('Club Fuite Identifiant', null, null, null, null, null);

insert into auth.users (id, email, encrypted_password, raw_user_meta_data, raw_app_meta_data)
values (
  '2d000000-0000-0000-0000-000000000001', 'fuite-actif@example.invalid',
  extensions.crypt('BonMotDePasse1', extensions.gen_salt('bf', 10)),
  jsonb_build_object('first_name', 'Fuite', 'last_name', 'Tests'),
  jsonb_build_object('club_id', (select id from test_club))
);
update public.profiles set status = 'active', contact_email = 'fuite@club.test',
  contact_email_confirmed_at = now()
where id = '2d000000-0000-0000-0000-000000000001';

select is(
  public.resolve_login_with_password('FUITE@club.test', 'BonMotDePasse1'),
  'fuite-actif@example.invalid',
  'bon mot de passe : l''identifiant du compte est rendu'
);
select is(
  public.resolve_login_with_password('fuite@club.test', 'MauvaisMotDePasse1'),
  null::text,
  'mauvais mot de passe : rien n''est révélé'
);
select is(
  public.resolve_login_with_password('fuite@club.test', ''),
  null::text,
  'sans mot de passe : rien n''est révélé'
);
select is(
  public.resolve_login_with_password('inconnu@club.test', 'BonMotDePasse1'),
  null::text,
  'adresse inconnue : même réponse vide'
);

select ok(
  not has_function_privilege('authenticated', 'public.resolve_login_with_password(text,text)', 'EXECUTE')
  and not has_function_privilege('anon', 'public.resolve_login_with_password(text,text)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.resolve_login_with_password(text,text)', 'EXECUTE'),
  'seule la clé de service appelle la vérification'
);

select * from finish();
rollback;
