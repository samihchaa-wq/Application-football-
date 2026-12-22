begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Codes d'invitation morts (message précis), profil inachevé retiré, identifiant
-- d'une adresse déjà confirmée. Transaction annulée.
create temporary table test_club on commit drop as
select * from public.create_club('Club Codes Tests', null, null, null, null, null);

select is(
  public.invite_code_failure_reason('ZZZZZZZZZZ'), 'unknown',
  'un code qui n''existe pas reste « inconnu »'
);

update public.clubs
set invite_code_expires_at = now() - interval '1 day'
where id = (select id from test_club);
select is(
  public.invite_code_failure_reason(
    (select invite_code from public.clubs where id = (select id from test_club))),
  'expired',
  'un code expiré est dit expiré'
);

update public.clubs
set invite_code_expires_at = now() + interval '1 day', invite_code_uses = 200
where id = (select id from test_club);
select is(
  public.invite_code_failure_reason(
    (select invite_code from public.clubs where id = (select id from test_club))),
  'exhausted',
  'un code utilisé 200 fois est dit épuisé'
);

select ok(
  not has_function_privilege('authenticated', 'public.invite_code_failure_reason(text)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.discard_unfinished_profile(uuid,uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.username_for_confirmed_email(text)', 'EXECUTE'),
  'réservé à la clé de service'
);

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
values ('1e000000-0000-0000-0000-000000000001', 'phantom@example.invalid',
        '{"first_name":"Fantome","last_name":"Test"}'::jsonb,
        jsonb_build_object('club_id', (select id from test_club)));

select is(
  (select count(*) from public.profiles where id = '1e000000-0000-0000-0000-000000000001'),
  1::bigint, 'le rattachement crée un profil en attente'
);
select is(
  public.discard_unfinished_profile(
    '1e000000-0000-0000-0000-000000000001', (select id from test_club)),
  true, 'le profil inachevé est retiré'
);
select is(
  (select count(*) from public.profiles where id = '1e000000-0000-0000-0000-000000000001'),
  0::bigint, 'plus de profil fantôme'
);
select is(
  (select count(*) from auth.users where id = '1e000000-0000-0000-0000-000000000001'),
  1::bigint, 'le compte de connexion reste'
);
select is(
  public.username_for_confirmed_email('personne@example.invalid'), null,
  'adresse sans compte : aucun identifiant'
);

select * from finish();
rollback;
