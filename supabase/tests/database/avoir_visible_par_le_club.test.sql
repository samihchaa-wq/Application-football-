begin;

do $grant$ begin
  grant execute on function public.platform_record_offline_payment(uuid,integer,text,date,text)
    to authenticated;
end $grant$;

set local search_path = public, extensions, pg_catalog;
select plan(9);

-- Deux clubs payés et facturés ; seul le premier est remboursé.
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;
insert into test_clubs
select 'a', (public.create_club('Club Avoir Alpha', 'VALPHA', null, null, null, null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Avoir Bravo', 'VBRAVO', null, null, null, null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select ('5f000000-0000-0000-0000-00000000000' || label)::uuid,
  'avoir-' || label || '@example.invalid',
  jsonb_build_object('first_name', 'Admin', 'last_name', upper(label)),
  jsonb_build_object('club_id', id)
from test_clubs;
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select '5f000000-0000-0000-0000-00000000000c', 'avoir-c@example.invalid',
  jsonb_build_object('first_name', 'Joueur', 'last_name', 'Alpha'),
  jsonb_build_object('club_id', id)
from test_clubs where label = 'a';
update public.profiles set status = 'active', role = 'admin'
where id in ('5f000000-0000-0000-0000-00000000000a', '5f000000-0000-0000-0000-00000000000b');
update public.profiles set status = 'active'
where id = '5f000000-0000-0000-0000-00000000000c';
insert into private.platform_operators (user_id)
values ('5f000000-0000-0000-0000-00000000000b');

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

select pg_temp.act_as('5f000000-0000-0000-0000-00000000000a');
set local role authenticated;
select public.admin_set_club_contact('Camille Dupont', null, null,
  '12 rue du Stade, 31650 Auzielle', null, null);
select is(public.get_my_club_credit_notes(), '[]'::jsonb,
  'sans remboursement, la liste est vide');
reset role;

select pg_temp.act_as('5f000000-0000-0000-0000-00000000000b');
set local role authenticated;
select public.platform_record_offline_payment(
  (select id from test_clubs where label = 'a'), 7900, 'virement', current_date, null);
reset role;

select private.apply_refund(
  (select id from public.club_payments
   where club_id = (select id from test_clubs where label = 'a')),
  7900, 'virement', 'Geste commercial', null, '5f000000-0000-0000-0000-00000000000b');

-- Un remboursement sans avoir émis n'a pas de numéro : il n'est pas montré.
insert into private.club_refunds (club_id, amount_cents, method, refunded_on)
values ((select id from test_clubs where label = 'a'), 100, 'virement', current_date);

select pg_temp.act_as('5f000000-0000-0000-0000-00000000000a');
set local role authenticated;
select is(jsonb_array_length(public.get_my_club_credit_notes()), 1,
  'l''administrateur du club voit l''avoir émis, et lui seul');
select matches(public.get_my_club_credit_notes() -> 0 ->> 'number', '^AV-\d{4}-\d{4}$',
  'avec son numéro');
select is((public.get_my_club_credit_notes() -> 0 ->> 'amount_cents')::int, 7900,
  'son montant');
select is(public.get_my_club_credit_notes() -> 0 ->> 'invoice_number',
  (select number from public.club_invoices where status = 'issued'),
  'la facture qu''il annule');
select is(public.get_my_club_credit_notes() -> 0 -> 'seller' ->> 'name',
  'Vendeur de test', 'et le vendeur, pour le PDF');
reset role;

select pg_temp.act_as('5f000000-0000-0000-0000-00000000000b');
set local role authenticated;
select is(public.get_my_club_credit_notes(), '[]'::jsonb,
  'l''administrateur d''un autre club n''en voit rien');
reset role;

select pg_temp.act_as('5f000000-0000-0000-0000-00000000000c');
set local role authenticated;
select throws_ok($$ select public.get_my_club_credit_notes() $$, '42501', null,
  'un joueur n''y a pas accès');
reset role;

select is(has_function_privilege('anon', 'public.get_my_club_credit_notes()', 'execute'),
  false, 'un visiteur non connecté non plus');

select * from finish();
rollback;
