-- La fin de saison attend la fin des votes de l'Homme du match.
--
-- Un club peut régler un vote de 48 h (jusqu'à 7 jours) et une correction de
-- 24 h. La saison pouvait alors être finie pendant le dernier vote : le titre
-- « Roi de l'Homme du match » était attribué sans cette dernière élection, et
-- jamais recalculé. Au bout du vote, la saison se finit normalement (à la main
-- ou la nuit suivante, automatiquement).
--
-- Généré depuis la version en place : seul le dernier contrôle est ajouté.

CREATE OR REPLACE FUNCTION private.assert_season_can_archive(p_season_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_season_id is null then
    raise exception 'Season id is required' using errcode = '22023';
  end if;

  -- A concurrent finalization/correction must finish before the archive reads
  -- match state and awards titles. The season row is already locked by the
  -- caller; these row locks close the opposite race on existing matches.
  perform 1
  from public.matches match
  where match.season_id = p_season_id
  for update;

  -- Un match jamais validé ne bloque plus l'archivage : il est clôturé
  -- (annulé) automatiquement, pour ne pas empêcher la saison suivante.
  -- Le drapeau lève seulement l'interdiction d'annuler un match dont le Live
  -- a démarré (voir private.guard_match_lifecycle_write).
  if exists (
    select 1
    from public.matches match
    where match.season_id = p_season_id
      and match.status not in ('termine', 'archive', 'annule')
  ) then
    perform set_config('as_grinta.auto_close_season', 'on', true);
    update public.matches
    set status = 'annule',
        updated_at = now()
    where season_id = p_season_id
      and status not in ('termine', 'archive', 'annule');
    perform set_config('as_grinta.auto_close_season', 'off', true);
  end if;

  if exists (
    select 1
    from public.matches match
    where match.season_id = p_season_id
      and match.status = 'termine'
      and private.match_postgame_correction_closes_at(match.id) > now()
  ) then
    raise exception
      'Une saison ne peut pas être archivée pendant une fenêtre de correction de match.'
      using errcode = '22023';
  end if;

  -- Le titre « Roi de l'Homme du match » se calcule à la fin de la saison : on
  -- clôt d'abord les votes échus, puis on attend ceux encore ouverts (un club
  -- peut régler un vote plus long que sa fenêtre de correction).
  perform private.transition_match_motm_election(election.match_id)
  from public.match_sport_motm_elections election
  join public.matches match on match.id = election.match_id
  where match.season_id = p_season_id
    and election.state = 'open'
    and election.closes_at <= now();

  if exists (
    select 1
    from public.match_sport_motm_elections election
    join public.matches match on match.id = election.match_id
    where match.season_id = p_season_id
      and match.status = 'termine'
      and election.state = 'open'
  ) then
    raise exception
      'Le vote de l’Homme du match est encore ouvert. Tu pourras finir la saison une fois le vote clos.'
      using errcode = '22023';
  end if;
end;
$function$;
