-- Saison de football : du 1er juillet au 30 juin.
--
-- Une saison n'avait qu'un nom (« 2026-2027 ») et aucune date. Les dates sont
-- maintenant des colonnes calculées à partir du nom : « 2026-2027 » va du
-- 01/07/2026 au 30/06/2027. Elles ne peuvent pas se désaccorder du nom, et
-- aucune création de saison existante n'a besoin de changer.

alter table public.seasons
  add column starts_on date
    generated always as (make_date(substring(name from 1 for 4)::integer, 7, 1)) stored,
  add column ends_on date
    generated always as (make_date(substring(name from 6 for 4)::integer, 6, 30)) stored;

comment on column public.seasons.starts_on is
  'Premier jour de la saison : 1er juillet de la première année du nom.';
comment on column public.seasons.ends_on is
  'Dernier jour de la saison : 30 juin de la seconde année du nom.';
