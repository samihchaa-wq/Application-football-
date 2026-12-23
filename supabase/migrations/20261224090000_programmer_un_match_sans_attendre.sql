-- Programmer un match (et enregistrer un pronostic) ne fait plus attendre.
--
-- Avant : chaque ligne de pronostic écrite recalculait tous les badges de la
-- personne. Programmer un match crée d'un coup une ligne vide par compte : tout
-- le club était recalculé pour rien, et de plus en plus lentement au fil des
-- saisons (0,7 seconde sur 0,8 pour 27 comptes et trois saisons).
--
-- Un pronostic ne compte dans un badge qu'une fois le match terminé, et la
-- validation du résultat recalcule déjà tout le club. Le calcul n'a donc lieu
-- ici que si le match est déjà terminé.
CREATE OR REPLACE FUNCTION public.trg_badges_on_prediction()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if exists (
    select 1 from public.matches match
    where match.id = new.match_id and match.status in ('termine', 'archive')
  ) then
    perform public.recalculate_profile_badges(new.profile_id);
  end if;
  return null;
end;
$function$;
