-- L'interrupteur du nouveau design, un par club, éteint au départ.
--
-- L'appli contient les deux habillages. Cette colonne dit lequel montrer ; les
-- données et les règles sont les mêmes dans les deux cas. Personne ne peut la
-- modifier depuis l'appli : `authenticated` n'a que la lecture sur la table.
alter table public.clubs
  add column nouveau_design boolean not null default false;

comment on column public.clubs.nouveau_design is
  'Vrai : les membres de ce club voient le nouveau design.';

-- Les applis ouvertes changent d'habillage sans être relancées.
drop trigger trg_club_configuration_identity on public.clubs;
create trigger trg_club_configuration_identity
after insert or update of name, short_name, primary_color, secondary_color,
  logo_path, kits, invite_code, timezone, status, nouveau_design on public.clubs
for each row execute function private.signal_club_configuration_change();
