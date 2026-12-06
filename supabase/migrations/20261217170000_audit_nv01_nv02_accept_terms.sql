-- Audit intrusion 06/12 (NV-01, NV-02) : accept_terms
--  - n'enregistre que la version des CGU actuellement publiée (avant : toute
--    date au bon format, y compris 2099-01-01) ;
--  - refuse une déclaration d'âge vide (avant : null passait le contrôle et
--    effaçait la déclaration du profil).
-- La version doit rester identique à `legalVersion` de
-- lib/features/legal/domain/legal_documents.dart (vérifié par
-- tool/tests/test_commercial_legal_versions.py) : à changer ici à chaque
-- nouvelle version des textes.
create or replace function public.accept_terms(p_version text, p_age_confirmation text)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_version text := btrim(coalesce(p_version, ''));
begin
  if private.uid() is null then
    raise exception 'Connexion requise.' using errcode = '42501';
  end if;
  if v_version <> '2026-12-06' then
    raise exception 'Version des conditions invalide.' using errcode = '22023';
  end if;
  if p_age_confirmation is null
     or p_age_confirmation not in ('15_or_more', 'parental_consent') then
    raise exception 'Indique ton âge ou l''accord d''un parent.' using errcode = '22023';
  end if;

  update public.profiles
  set terms_version = v_version,
      terms_accepted_at = now(),
      age_confirmation = p_age_confirmation,
      updated_at = now()
  where id = private.uid();
end;
$$;
