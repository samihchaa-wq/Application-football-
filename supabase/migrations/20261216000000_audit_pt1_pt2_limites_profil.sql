-- Audit PT1 / PT2 : limites sur le profil.
-- PT1 : prénom, nom et surnom n'avaient aucune longueur maximale.
-- PT2 : photo_url acceptait « javascript: », une adresse externe ou 5 000 caractères ;
--       seul un chemin relatif du bucket est légitime.
-- NOT VALID : les lignes existantes ne sont pas revérifiées (elles sont saines en production),
-- toute écriture future l'est.
alter table public.profiles
  add constraint profiles_first_name_len_chk check (char_length(first_name) <= 100) not valid,
  add constraint profiles_last_name_len_chk check (char_length(last_name) <= 100) not valid,
  add constraint profiles_surnom_len_chk check (surnom is null or char_length(surnom) <= 100) not valid,
  add constraint profiles_photo_url_chk check (
    photo_url is null
    or (char_length(photo_url) <= 300 and photo_url !~* '^[a-z][a-z0-9+.-]*:' and photo_url !~ '^//')
  ) not valid;
