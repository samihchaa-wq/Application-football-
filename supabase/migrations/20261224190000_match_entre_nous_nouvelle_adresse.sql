-- « Match entre nous » dont l'horaire et l'adresse changent ensemble : seul le
-- nouvel horaire était annoncé, et les joueurs pouvaient aller au mauvais
-- endroit. Le message « Adresse du match modifiée » ne part pas quand l'horaire
-- bouge dans la même écriture (un report déplace déjà le rendez-vous tout seul).
-- L'adresse s'écrit donc à part, comme pour un match contre une autre équipe.
-- Le reste de la fonction est identique.
create or replace function public.update_internal_match(p_match_id uuid, p_season_id uuid, p_match_date date, p_match_time time without time zone, p_address text, p_expected_updated_at timestamp with time zone)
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
      updated_at = now()
  where id = p_match_id;
  update public.matches set address = v_address where id = p_match_id;

  perform private.configure_match_sport_workflow(p_match_id, 30);

  return true;
end;
$function$;
