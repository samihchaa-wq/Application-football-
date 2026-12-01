-- Audit L03 : le motif d'indisponibilité devient facultatif (donnée de santé
-- potentielle : on ne force plus à la saisir).
ALTER TABLE public.player_unavailabilities ALTER COLUMN reason DROP NOT NULL;
ALTER TABLE public.player_unavailabilities DROP CONSTRAINT player_unavailabilities_reason_filled;
ALTER TABLE public.player_unavailabilities ADD CONSTRAINT player_unavailabilities_reason_filled
  CHECK (reason IS NULL OR (char_length(btrim(reason)) >= 1 AND char_length(btrim(reason)) <= 200));

CREATE OR REPLACE FUNCTION "public"."set_my_unavailability"("p_id" "uuid", "p_starts_on" "date", "p_ends_on" "date", "p_reason" "text") RETURNS "jsonb"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO ''
    AS $$
declare
  v_actor uuid := (select private.uid());
  v_today date := (now() at time zone 'Europe/Paris')::date;
  v_reason text := nullif(btrim(p_reason), '');
  v_id uuid;
  v_previous_end date;
begin
  perform private.require_sports_management_enabled();
  if not private.is_active_profile() then
    raise exception 'Active profile required' using errcode = '42501';
  end if;

  if p_starts_on is null or p_ends_on is null then
    raise exception 'Les deux dates de la période sont obligatoires.'
      using errcode = '22023';
  end if;
  if p_ends_on < p_starts_on then
    raise exception 'La fin de la période ne peut pas précéder son début.'
      using errcode = '22023';
  end if;
  if p_ends_on > p_starts_on + 366 then
    raise exception 'Une indisponibilité ne peut pas dépasser un an.'
      using errcode = '22023';
  end if;
  if p_ends_on < v_today then
    raise exception 'Une indisponibilité déjà terminée ne peut pas être déclarée.'
      using errcode = '22023';
  end if;
  if v_reason is not null and char_length(v_reason) > 200 then
    raise exception 'La raison ne peut pas dépasser 200 caractères.'
      using errcode = '22023';
  end if;

  if p_id is not null then
    select unavailability.ends_on
    into v_previous_end
    from public.player_unavailabilities unavailability
    where unavailability.id = p_id
      and unavailability.profile_id = v_actor
    for update;

    if not found then
      raise exception 'Indisponibilité introuvable.' using errcode = 'P0002';
    end if;
    if v_previous_end < v_today then
      raise exception 'Une indisponibilité terminée ne peut plus être modifiée.'
        using errcode = '22023';
    end if;
  end if;

  if exists (
    select 1
    from public.player_unavailabilities unavailability
    where unavailability.profile_id = v_actor
      and unavailability.id is distinct from p_id
      and daterange(unavailability.starts_on, unavailability.ends_on, '[]')
          && daterange(p_starts_on, p_ends_on, '[]')
  ) then
    raise exception 'Cette période en chevauche une autre déjà déclarée.'
      using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.player_unavailabilities (
      profile_id, starts_on, ends_on, reason
    ) values (
      v_actor, p_starts_on, p_ends_on, v_reason
    )
    returning id into v_id;
  else
    update public.player_unavailabilities unavailability
    set starts_on = p_starts_on,
        ends_on = p_ends_on,
        reason = v_reason,
        updated_at = now()
    where unavailability.id = p_id
      and unavailability.profile_id = v_actor
    returning unavailability.id into v_id;
  end if;

  return jsonb_build_object(
    'id', v_id,
    'synchronized_matches', private.sync_player_unavailability(v_actor)
  );
end;
$$;
