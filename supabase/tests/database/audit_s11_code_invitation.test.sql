begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select matches(
  private.generate_invite_code(),
  '^[A-HJ-NP-Z2-9]{10}$',
  'le code généré a 10 caractères lisibles'
);

insert into public.clubs (name, short_name, invite_code, invite_code_expires_at)
values
  ('Club Code Valide', 'CCV', 'VALIDCODE2', now() + interval '1 day'),
  ('Club Code Expire', 'CCE', 'EXPIRECOD2', now() - interval '1 day'),
  ('Club Code Epuise', 'CCP', 'EPUISECOD2', now() + interval '1 day');

update public.clubs set invite_code_uses = 200 where invite_code = 'EPUISECOD2';

select is(
  (select count(*) from public.club_for_invite_code('validcode2')),
  1::bigint,
  'un code valide retrouve son club'
);

select is(
  (select invite_code_uses from public.clubs where invite_code = 'VALIDCODE2'),
  1,
  'la recherche réussie est comptée'
);

select is(
  (select count(*) from public.club_for_invite_code('EXPIRECOD2')),
  0::bigint,
  'un code expiré est refusé'
);

select is(
  (select count(*) from public.club_for_invite_code('EPUISECOD2')),
  0::bigint,
  'un code épuisé est refusé'
);

select * from finish();
rollback;
