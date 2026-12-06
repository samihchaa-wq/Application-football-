-- Audit de logique du 06/12/2026 : LG11.
-- Le compte rendu (saisie manuelle ou après le Live) ne peut plus être validé
-- sans aucun titulaire : les statistiques de l'équipe (matchs joués) et des
-- joueurs divergeaient. Les buts sans buteur restent permis (avertissement),
-- comme dans le Live.
--
-- La fonction est modifiée à partir de sa définition en vigueur au moment de
-- l'application : la migration ne dépend donc pas de l'ordre de fusion avec
-- les autres correctifs qui touchent la même fonction (minute de but, LG9).
begin;

do $migration$
declare
  v_def text;
  v_anchor constant text := $anchor$  if v_present_count = 0 then
    raise exception 'Il faut au moins un joueur présent.' using errcode = '22023';
  end if;
$anchor$;
begin
  select pg_get_functiondef(
    'private.submit_match_sport_report(uuid,integer,integer,jsonb,jsonb,text)'::regprocedure
  ) into v_def;

  if position(v_anchor in v_def) = 0 then
    raise exception 'LG11 : point d''insertion introuvable dans submit_match_sport_report';
  end if;

  v_def := replace(v_def, v_anchor, v_anchor || $added$
  -- LG11 : un compte rendu sans titulaire fausse les statistiques de
  -- l'équipe et des joueurs. Refusé, que le compte rendu vienne du Live ou
  -- de la saisie manuelle.
  if v_field_count = 0 then
    raise exception 'Place au moins un titulaire sur le terrain avant de valider le compte rendu.'
      using errcode = '22023';
  end if;
$added$);

  execute v_def;
end;
$migration$;

commit;
