-- Météo : seulement quand le match entre dans les prévisions.
--
-- Un club peut ouvrir ses matchs jusqu'à 21 jours avant. Les prévisions, elles,
-- s'arrêtent à 8 jours : pour un match plus lointain, l'heure la plus proche
-- était celle du dernier jour connu, affichée comme « Météo au coup d'envoi ».

CREATE OR REPLACE FUNCTION public.internal_match_weather_candidates(p_match_id uuid DEFAULT NULL::uuid, p_now timestamp with time zone DEFAULT now())
 RETURNS TABLE(match_id uuid, kickoff_at timestamp with time zone, planned_duration_minutes integer, resolved_address text, cached_latitude double precision, cached_longitude double precision, cached_geocoded_address text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select
    match.id,
    match.kickoff_at,
    match.planned_duration_minutes,
    address.resolved_address,
    weather.latitude,
    weather.longitude,
    weather.geocoded_address
  from public.matches match
  left join public.opponents opponent on opponent.id = match.opponent_id
  left join public.club_settings club on club.id
  left join public.match_weather weather on weather.match_id = match.id
  cross join lateral (
    select coalesce(
      nullif(btrim(match.address), ''),
      case
        when match.location = 'domicile'
          then nullif(btrim(club.home_address), '')
        else nullif(btrim(opponent.address), '')
      end
    ) as resolved_address
  ) address
  where match.status = 'a_venir'
    and match.kickoff_at is not null
    and match.kickoff_at > p_now
    -- Les prévisions s'arrêtent à 8 jours : au-delà, rien à demander.
    and match.kickoff_at <= p_now + interval '7 days'
    and private.match_features_open_at(match.kickoff_at) <= p_now
    and address.resolved_address is not null
    and (p_match_id is null or match.id = p_match_id)
    and (
      weather.match_id is null
      or weather.forecast_for is distinct from match.kickoff_at
      or weather.geocoded_address is distinct from address.resolved_address
      or weather.fetched_at is null
      or weather.fetched_at <= p_now - private.match_weather_refresh_interval(
        match.kickoff_at,
        p_now
      )
    )
  order by match.kickoff_at;
$function$;

-- Prévisions déjà enregistrées pour un match trop lointain : elles sont
-- fausses. Elles reviennent toutes seules à 7 jours du match.
delete from public.match_weather where forecast_for > now() + interval '7 days';
