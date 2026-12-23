begin;

do $grant$ begin
  grant execute on function public.platform_record_offline_payment(uuid,integer,text,date,text)
    to authenticated;
end $grant$;

set local search_path = public, extensions, pg_catalog;
select plan(9);

-- Un club paie avant d'avoir renseigné son adresse : l'administrateur est
-- prévenu, et la facture part dès qu'il l'ajoute, sans action de l'éditeur.
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Adresse Alpha', 'AALPHA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Adresse Bravo', 'ABRAVO', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select ('4f000000-0000-0000-0000-00000000000' || label)::uuid,
  'adr-' || label || '@example.invalid',
  jsonb_build_object('first_name', 'Admin', 'last_name', upper(label)),
  jsonb_build_object('club_id', id)
from test_clubs;
update public.profiles set status = 'active', role = 'admin'
where id::text like '4f000000-%';
insert into private.platform_operators (user_id)
values ('4f000000-0000-0000-0000-00000000000b');

create function pg_temp.act_as(p_user text) returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
end;
$$;

update private.invoice_settings
set seller_name = 'Vendeur de test', seller_address = '1 rue du Test, 31000 Toulouse',
    siret = '12345678900012', contact_email = 'contact@example.invalid';

select pg_temp.act_as('4f000000-0000-0000-0000-00000000000a');
set local role authenticated;
select is((public.admin_get_club_subscription() ->> 'invoice_needs_address')::boolean,
  false, 'sans paiement, rien n''est demandé');
reset role;

select pg_temp.act_as('4f000000-0000-0000-0000-00000000000b');
set local role authenticated;
select public.platform_record_offline_payment(
  (select id from test_clubs where label = 'a'), 7900, 'virement', current_date, null);
select public.platform_record_offline_payment(
  (select id from test_clubs where label = 'b'), 7900, 'virement', current_date, null);
reset role;

select pg_temp.act_as('4f000000-0000-0000-0000-00000000000a');
set local role authenticated;
select is((public.admin_get_club_subscription() ->> 'invoice_needs_address')::boolean,
  true, 'payé sans adresse : l''administrateur est prévenu');
select is((select count(*)::int from public.club_invoices), 0,
  'la facture en attente n''est pas montrée');

select lives_ok($$
  select public.admin_set_club_contact('Camille Dupont', null, null, null, null, null)
$$, 'un contact enregistré sans adresse ne casse rien');
select is((select count(*)::int from public.club_invoices), 0,
  'toujours pas de facture sans adresse');

select public.admin_set_club_contact('Camille Dupont', null, null,
  '12 rue du Stade, 31650 Auzielle', null, null);
select is((select buyer_address from public.club_invoices where status = 'issued'),
  '12 rue du Stade, 31650 Auzielle', 'l''adresse ajoutée, la facture part aussitôt');
select is((public.admin_get_club_subscription() ->> 'invoice_needs_address')::boolean,
  false, 'plus rien n''est demandé');
reset role;

select is((select status from public.club_invoices
           where club_id = (select id from test_clubs where label = 'b')),
  'pending', 'la facture d''un autre club ne bouge pas');

-- Une adresse corrigée ensuite ne change pas une facture déjà émise.
select pg_temp.act_as('4f000000-0000-0000-0000-00000000000a');
set local role authenticated;
select public.admin_set_club_contact('Camille Dupont', null, null,
  '99 rue Neuve, 31000 Toulouse', null, null);
select is((select string_agg(buyer_address, ' | ') from public.club_invoices),
  '12 rue du Stade, 31650 Auzielle', 'la facture émise reste telle quelle');
reset role;

select * from finish();
rollback;
