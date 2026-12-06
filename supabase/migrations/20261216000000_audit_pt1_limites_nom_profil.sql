-- Audit PT1 : prénom, nom et surnom n'avaient aucune longueur maximale.
-- (PT2, photo_url, est couvert par la migration 20261215100000 : la photo doit être
-- dans le dossier du profil.) NOT VALID : lignes existantes non revérifiées (saines en production).
alter table public.profiles
  add constraint profiles_first_name_len_chk check (char_length(first_name) <= 100) not valid,
  add constraint profiles_last_name_len_chk check (char_length(last_name) <= 100) not valid,
  add constraint profiles_surnom_len_chk check (surnom is null or char_length(surnom) <= 100) not valid;
