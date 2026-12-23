-- Refus « quelqu'un a modifié entre-temps » : la personne n'avait jamais la
-- réponse.
--
-- L'API (PostgREST) considère le code 40001 comme une panne passagère et
-- rejoue la demande sans limite, même une fois l'appli fermée. Nos fonctions
-- s'en servaient pour refuser un écran périmé : le refus ne partait jamais,
-- l'appli restait bloquée, et la base rejouait la même demande des centaines
-- de fois par seconde (128 millions de transactions annulées relevées en
-- production le 22/12/2026).
--
-- PT409 donne la même information (conflit, HTTP 409) et n'est jamais rejoué.
-- PT503 remplace « réessaie dans un instant » (HTTP 503). Seuls ces codes
-- changent dans les fonctions ci-dessous.

CREATE OR REPLACE FUNCTION public.admin_update_match_complete(p_match_id uuid, p_season_id uuid, p_opponent_id uuid, p_match_date date, p_match_time time without time zone, p_location text, p_status text, p_win numeric, p_draw numeric, p_loss numeric, p_expected_updated_at timestamp with time zone, p_squad_size_limit integer DEFAULT NULL::integer, p_address text DEFAULT NULL::text, p_remember_address_as_default boolean DEFAULT false, p_match_type text DEFAULT 'championnat'::text, p_jersey_note text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_status text;
  v_kickoff_at timestamptz;
  v_updated_at timestamptz;
  v_squad_size_limit integer;
begin
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_expected_updated_at is null then
    raise exception 'Recharge le match avant de l’enregistrer.' using errcode = 'PT409';
  end if;

  select match.status, match.kickoff_at, match.updated_at
  into v_status, v_kickoff_at, v_updated_at
  from public.matches match
  where match.id = p_match_id
  for update;

  if not found then
    raise exception 'Match not found' using errcode = 'PT404';
  end if;
  if v_updated_at is distinct from p_expected_updated_at then
    raise exception 'Un autre administrateur a modifié ce match. Recharge l’écran avant d’enregistrer.'
      using errcode = 'PT409';
  end if;
  if v_status <> 'a_venir' then
    raise exception 'Un match passé ou annulé ne se modifie plus depuis la fiche match.'
      using errcode = '22023';
  end if;
  if v_kickoff_at is not null
     and now() >= private.match_prediction_closes_at(v_kickoff_at) then
    raise exception 'Le match est verrouillé depuis l’ouverture du Live.'
      using errcode = '22023';
  end if;

  v_squad_size_limit := private.resolve_match_squad_size_limit(
    p_squad_size_limit
  );

  perform private.update_match_with_sport_limit(
    p_match_id,
    p_season_id,
    p_opponent_id,
    p_match_date,
    p_match_time,
    p_location,
    p_status,
    p_win,
    p_draw,
    p_loss,
    v_squad_size_limit
  );

  perform public.admin_set_match_address(
    p_match_id, p_address, p_remember_address_as_default
  );
  perform public.admin_set_match_type(p_match_id, p_match_type);
  perform public.admin_set_match_jersey(p_match_id, p_jersey_note);

  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.update_internal_match(p_match_id uuid, p_season_id uuid, p_match_date date, p_match_time time without time zone, p_address text, p_expected_updated_at timestamp with time zone)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_status text;
  v_kickoff_at timestamptz;
  v_updated_at timestamptz;
  v_address text := nullif(btrim(p_address), '');
begin
  if not public.is_match_staff() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;
  if p_match_id is null or p_season_id is null or p_match_date is null or p_match_time is null then
    raise exception 'Match, saison, date et heure requis.' using errcode = '22023';
  end if;
  if p_expected_updated_at is null then
    raise exception 'Recharge le match avant de l’enregistrer.' using errcode = 'PT409';
  end if;
  if p_match_date < date '2000-01-01' or p_match_date > date '2100-12-31' then
    raise exception 'Date de match hors limites.' using errcode = '22023';
  end if;
  if v_address is not null and char_length(v_address) > 300 then
    raise exception 'Address cannot exceed 300 characters' using errcode = '22023';
  end if;

  select
    m.status,
    coalesce(
      m.kickoff_at,
      ((m.match_date + m.match_time) at time zone 'Europe/Paris')
    ),
    m.updated_at
  into v_status, v_kickoff_at, v_updated_at
  from public.matches m
  where m.id = p_match_id
    and m.match_type = 'entre_nous'
  for update;

  if v_status is null then
    raise exception 'Match entre nous introuvable.' using errcode = 'PT404';
  end if;
  if v_updated_at is distinct from p_expected_updated_at then
    raise exception 'Un autre administrateur a modifié ce match. Recharge l’écran avant d’enregistrer.'
      using errcode = 'PT409';
  end if;
  if v_status <> 'a_venir' then
    raise exception 'Un match passé ou annulé ne se modifie plus depuis la fiche match.'
      using errcode = '22023';
  end if;
  if v_kickoff_at is null then
    raise exception 'Horaire du match introuvable : modification refusée.' using errcode = '22023';
  end if;
  if now() >= private.match_prediction_closes_at(v_kickoff_at) then
    raise exception 'Le match est verrouillé depuis l’ouverture du Live.'
      using errcode = '22023';
  end if;
  if ((p_match_date + p_match_time) at time zone 'Europe/Paris') <= now() then
    raise exception 'La date et l’heure doivent être à venir.' using errcode = '22023';
  end if;
  if not exists (select 1 from public.seasons s where s.id = p_season_id) then
    raise exception 'Saison introuvable.' using errcode = 'PT404';
  end if;

  update public.matches
  set season_id = p_season_id,
      match_date = p_match_date,
      match_time = p_match_time,
      address = v_address,
      updated_at = now()
  where id = p_match_id;

  perform private.configure_match_sport_workflow(p_match_id, 30);

  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION private.lock_match_composition_version(p_match_id uuid, p_expected_version integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_current_version integer;
begin
  if p_expected_version is null then
    return;
  end if;

  perform private.require_sports_management_enabled();
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;

  select composition.version
  into v_current_version
  from public.match_compositions composition
  where composition.match_id = p_match_id
  for update;

  if found and v_current_version is distinct from p_expected_version then
    raise exception
      'Un autre administrateur a modifié cette composition. Recharge l’écran avant d’enregistrer.'
      using errcode = 'PT409';
  end if;
end;
$function$;

CREATE OR REPLACE FUNCTION private.save_match_live_lineup_versioned(p_match_id uuid, p_entries jsonb, p_substitution jsonb, p_expected_lineup_revision integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_current_revision integer;
begin
  perform private.require_sports_management_enabled();

  if not private.is_match_live_actor(p_match_id) then
    raise exception 'Action réservée au coach ou à l’administrateur.' using errcode = '42501';
  end if;

  if p_expected_lineup_revision is null or p_expected_lineup_revision < 0 then
    raise exception 'La version de la composition manque. Recharge l’écran.' using errcode = '22023';
  end if;

  select session.lineup_revision
  into v_current_revision
  from public.match_live_sessions session
  where session.match_id = p_match_id
  for update;

  if not found then
    raise exception 'Le Live de ce match est introuvable. Recharge l’écran.' using errcode = 'PT404';
  end if;

  if v_current_revision is distinct from p_expected_lineup_revision then
    raise exception
      'La composition Live a été modifiée entre-temps. Recharge l’écran avant d’enregistrer.'
      using errcode = 'PT409';
  end if;

  return private.save_match_live_lineup(
    p_match_id,
    p_entries,
    p_substitution
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.adjust_match_live_score_idempotent(p_match_id uuid, p_team text, p_delta integer, p_scorer_participant_id uuid, p_operation_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor_id uuid := (select private.uid());
  v_inserted boolean;
  v_existing private.match_live_score_commands%rowtype;
begin
  if v_actor_id is null then
    raise exception 'Ta session a expiré. Reconnecte-toi.' using errcode = '42501';
  end if;

  perform private.require_sports_management_enabled();

  if not private.is_match_live_actor(p_match_id) then
    raise exception 'Action réservée au coach ou à l’administrateur.' using errcode = '42501';
  end if;

  if p_operation_id is null then
    raise exception 'Action sur le score incomplète. Réessaie.' using errcode = '22023';
  end if;

  insert into private.match_live_score_commands(
    actor_id,
    operation_id,
    match_id,
    team,
    delta,
    scorer_participant_id
  )
  values (
    v_actor_id,
    p_operation_id,
    p_match_id,
    p_team,
    p_delta,
    p_scorer_participant_id
  )
  on conflict (actor_id, operation_id) do nothing
  returning true into v_inserted;

  if coalesce(v_inserted, false) then
    return private.adjust_match_live_score(
      p_match_id,
      p_team,
      p_delta,
      p_scorer_participant_id
    );
  end if;

  select command.*
  into v_existing
  from private.match_live_score_commands command
  where command.actor_id = v_actor_id
    and command.operation_id = p_operation_id;

  if not found then
    raise exception 'Action momentanément indisponible. Réessaie.' using errcode = 'PT503';
  end if;

  if v_existing.match_id is distinct from p_match_id
     or v_existing.team is distinct from p_team
     or v_existing.delta is distinct from p_delta
     or v_existing.scorer_participant_id is distinct from p_scorer_participant_id then
    raise exception 'Cette action sur le score a déjà été envoyée. Recharge l’écran.'
      using errcode = '22023';
  end if;

  return private.match_live_snapshot(p_match_id);
end;
$function$;
