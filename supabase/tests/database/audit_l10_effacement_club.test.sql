begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Audit L10 : effacement d'un club impayé depuis 3 ans.
-- Cas testés : membres et données du club, fichiers des membres, club voisin
-- intact, compte de l'éditeur conservé, factures et avoirs conservés.

create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Effacement Alpha', 'CEA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Effacement Bravo', 'CEB', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.id || '@example.invalid',
  jsonb_build_object('first_name', v.first_name, 'last_name', 'Tests'),
  jsonb_build_object('club_id', (select id from test_clubs where label = v.club))
from (values
  ('8d000000-0000-0000-0000-00000000000a', 'Admin', 'a'),
  ('8d000000-0000-0000-0000-00000000000b', 'Membre', 'a'),
  ('8d000000-0000-0000-0000-0000000000b1', 'Voisin', 'b'),
  ('8d000000-0000-0000-0000-0000000000e1', 'Editeur', 'a')
) as v(id, first_name, club);
update public.profiles set status = 'active' where id::text like '8d000000-%';
insert into private.platform_operators (user_id) values ('8d000000-0000-0000-0000-0000000000e1');

insert into storage.objects (bucket_id, name, owner_id) values
  ('profile-photos', '8d000000-0000-0000-0000-00000000000b/photo.png', '8d000000-0000-0000-0000-00000000000b'),
  ('profile-photos', '8d000000-0000-0000-0000-0000000000b1/photo.png', '8d000000-0000-0000-0000-0000000000b1');

update private.invoice_settings
set seller_name = 'Éditeur Test', seller_address = '1 rue Test, Paris',
    siret = '12345678900012', contact_email = 'editeur@example.invalid';
update public.club_settings set postal_address = '3 rue du Stade, 31000 Toulouse'
where club_id = (select id from test_clubs where label = 'a');

select set_config('request.jwt.claims',
  '{"sub":"8d000000-0000-0000-0000-0000000000e1","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select lives_ok(
  format($$select public.platform_record_manual_payment(%L, 7900, 'cheque', current_date, null, 'Chèque L10')$$,
         (select id from test_clubs where label = 'a')),
  'un paiement est enregistré (donc une facture)');
reset role;

select set_config('request.jwt.claims', '', true);
update public.club_subscriptions set auto_suspended_at = now() - interval '3 years 1 day'
where club_id = (select id from test_clubs where label = 'a');
update public.clubs set status = 'suspended' where id = (select id from test_clubs where label = 'a');

-- Un club impayé depuis moins de 3 ans n'est pas touché.
select is(private.purge_expired_clubs(now() - interval '10 days'), 0,
  'avant 3 ans, rien n''est effacé');

-- Un club impayé depuis 3 ans mais jamais prévenu n'est pas effacé.
select is(private.purge_expired_clubs(), 0, 'sans avertissement livré, rien n''est effacé');
insert into private.club_purge_warnings (club_id, purge_at, recipients, sent_at, delivered_at)
select id, now(), 1, now() - interval '8 days', now() - interval '8 days'
from test_clubs where label = 'a';

select is(private.purge_expired_clubs(), 1, 'le club impayé depuis 3 ans et prévenu est effacé');
select is((select count(*)::int from public.clubs where name = 'Club Effacement Alpha'), 0, 'le club a disparu');
select is((select count(*)::int from public.profiles
  where id in ('8d000000-0000-0000-0000-00000000000a', '8d000000-0000-0000-0000-00000000000b')), 0,
  'les profils de ses membres sont effacés');
select is((select count(*)::int from auth.users
  where id in ('8d000000-0000-0000-0000-00000000000a', '8d000000-0000-0000-0000-00000000000b')), 0,
  'les comptes de connexion de ses membres sont effacés');
select is((select count(*)::int from storage.objects
  where owner_id = '8d000000-0000-0000-0000-00000000000b'), 0,
  'les fichiers de ses membres sont effacés');
select is((select count(*)::int from storage.objects
  where owner_id = '8d000000-0000-0000-0000-0000000000b1'), 1,
  'les fichiers d''un autre club sont intacts');
select is((select count(*)::int from public.clubs where name = 'Club Effacement Bravo'), 1, 'l''autre club est intact');
select is((select count(*)::int from auth.users
  where id = '8d000000-0000-0000-0000-0000000000e1'), 1,
  'le compte de l''éditeur est conservé');
select is((select count(*)::int from public.club_invoices
  where buyer_name = 'Club Effacement Alpha' and status = 'issued' and club_id is null), 1,
  'la facture est conservée sans lien vers le club');

select * from finish();
rollback;
