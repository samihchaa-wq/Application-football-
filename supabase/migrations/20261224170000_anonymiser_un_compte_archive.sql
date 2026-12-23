-- Supprimer un compte archivé : ses matchs et ses statistiques restent sous le
-- nom « Ancien joueur », puis « Ancien joueur 2 » pour le suivant du club. Ce
-- chiffre, écrit aussi dans le compte archivé, était refusé par le contrôle des
-- noms (lettres seulement) : tout le renommage s'annulait et le vrai nom restait
-- dans l'historique. Le contrôle vise ce que les gens saisissent : il laisse
-- passer le nom écrit par l'anonymisation elle-même.
create or replace function public.validate_profile_names()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  if coalesce(current_setting('as_grinta.allow_postmatch_composition_write', true), '')
     = 'identity' then
    return new;
  end if;
  if not public.is_valid_person_name(new.first_name) then
    raise exception 'Le prénom ne doit contenir que des lettres (ni emoji, ni chiffre, ni symbole).'
      using errcode = '23514';
  end if;
  if not public.is_valid_person_name(new.last_name) then
    raise exception 'Le nom ne doit contenir que des lettres (ni emoji, ni chiffre, ni symbole).'
      using errcode = '23514';
  end if;
  if not public.is_valid_person_name(new.surnom) then
    raise exception 'Le surnom ne doit contenir que des lettres (ni emoji, ni chiffre, ni symbole).'
      using errcode = '23514';
  end if;
  return new;
end;
$function$;
