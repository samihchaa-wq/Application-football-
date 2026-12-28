begin;

set local search_path = public, extensions, pg_catalog;
select plan(5);

-- Le nouveau design est celui de tous les clubs, présents et à venir.

select is(
  (select count(*) from public.clubs where not nouveau_design),
  0::bigint,
  'aucun club n''est resté sur l''ancien design'
);

create temporary table neuf on commit drop as
select (public.create_club('Club De Demain', 'DEMAIN', null, null, null, null)).id;

select ok(
  (select nouveau_design from public.clubs where id = (select id from neuf)),
  'un club créé demain a le nouveau design'
);
select is(
  (select count(*) from public.badges
   where metric = 'app_days' and club_id = (select id from neuf)),
  4::bigint,
  'avec ses quatre badges « jours sur l''appli »'
);

-- Le retour en arrière reste possible, club par club, jamais depuis l'appli.
update public.clubs set nouveau_design = false where id = (select id from neuf);
select ok(
  (select not nouveau_design from public.clubs where id = (select id from neuf)),
  'un club peut encore être remis à l''ancien'
);
select ok(
  not has_column_privilege('authenticated', 'public.clubs', 'nouveau_design', 'update')
  and not has_column_privilege('anon', 'public.clubs', 'nouveau_design', 'update'),
  'personne ne le change depuis l''appli'
);

select * from finish();
rollback;
