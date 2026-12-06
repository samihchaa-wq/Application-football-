-- Audit PW10 : le coach apparaissait en tête de la liste d'attente côté joueur (entrée
-- ancienne, restée en base) mais pas côté admin (l'ouverture admin supprime les entrées du
-- coach : il n'est pas un joueur de rotation). Décision de Samih : le coach est visible des deux
-- côtés. La charge utile commune retire donc le coach de 'entries' (rotation inchangée) et le
-- renvoie à part dans 'coaches' (sans position).
CREATE OR REPLACE FUNCTION private.sport_waitlist_payload(p_season_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'season_id', s.id,
    'season_name', s.name,
    'entries', coalesce(jsonb_agg(jsonb_build_object(
      'season_player_id', p.id,
      'first_name', p.first_name,
      'last_name', p.last_name,
      'display_name', coalesce(nullif(btrim(profile.surnom), ''),
        nullif(btrim(profile.first_name), ''), btrim(p.first_name)),
      'position', e.position,
      'previous_season_attendance_count', e.previous_season_attendance_count,
      'previous_season_match_count', e.previous_season_match_count,
      'current_season_waitlist_count', e.manual_waitlist_count,
      'source', e.source,
      'updated_at', e.updated_at
    ) order by e.position) filter (where p.id is not null and not p.is_coach), '[]'::jsonb),
    -- Coach : affiché à part (sans position, hors rotation), identique côté joueur et admin.
    'coaches', coalesce((
      select jsonb_agg(jsonb_build_object(
        'season_player_id', c.id,
        'first_name', c.first_name,
        'last_name', c.last_name,
        'display_name', coalesce(nullif(btrim(cp.surnom), ''),
          nullif(btrim(cp.first_name), ''), btrim(c.first_name))
      ) order by lower(c.last_name), lower(c.first_name))
      from public.season_players c
      left join public.profiles cp on cp.id = c.profile_id
      where c.season_id = s.id and c.is_coach and c.is_active
    ), '[]'::jsonb)
  )
  from public.seasons s
  left join public.sport_waitlist_entries e on e.season_id = s.id
  left join public.season_players p on p.id = e.season_player_id
  left join public.profiles profile on profile.id = p.profile_id
  where s.id = p_season_id
  group by s.id, s.name;
$function$;
