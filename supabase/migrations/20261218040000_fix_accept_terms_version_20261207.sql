-- Correctif : la version des CGU publiée dans l'appli est passée à 2026-12-07
-- (PR 428) sans que accept_terms suive : tout joueur qui acceptait les conditions
-- était refusé (« Version des conditions invalide »). Même fonction que
-- 20261217170000, seule la version change. Elle doit rester identique à
-- `legalVersion` (lib/features/legal/domain/legal_documents.dart), vérifié par
-- tool/tests/test_commercial_legal_versions.py.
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
  if v_version <> '2026-12-07' then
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
