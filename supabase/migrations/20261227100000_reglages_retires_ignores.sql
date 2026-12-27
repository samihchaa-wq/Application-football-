-- Nouveau design : un réglage retiré ne compte plus.
--
-- Le nouveau design garde 13 réglages sur 70, les autres sont une règle fixe,
-- la même pour tous les clubs (docs/refonte/ecrans/reglages-club/decisions.md).
-- Mais les valeurs enregistrées avant agissaient encore : un club qui fermait
-- ses pronostics 1 h avant le match gardait 1 h, sans écran pour le voir ni le
-- changer.
--
-- Interrupteur allumé (clubs.nouveau_design), la valeur enregistrée d'un réglage
-- retiré est ignorée et la valeur par défaut du catalogue s'applique : c'est
-- justement la règle fixe. Rien n'est effacé : interrupteur éteint, le club
-- retrouve ses valeurs. Un club resté sur l'ancien design ne change pas.
--
-- Toutes les règles sont lues par private.club_rule et toutes les fonctions à
-- allumer par private.club_module_enabled : les horaires, le barème, les cotes,
-- le direct et les notifications suivent sans autre changement.

-- ---------------------------------------------------------------------------
-- 1. Ce qui est fixe dans le nouveau design
-- ---------------------------------------------------------------------------
-- La liste est celle des réglages retirés, pas des réglages gardés : une règle
-- ajoutée plus tard au catalogue marche donc tout de suite. Un essai rappelle
-- alors de décider si elle est réglable ou fixe.
create function private.new_design_fixed_rules() returns text[]
language sql immutable
set search_path to ''
as $$
  select array[
    -- Convocations
    'features_open_hour', 'notify_availability_open',
    'notify_availability_reminders', 'notify_availability_j3',
    'notify_availability_j1', 'notify_convocation',
    'notify_convocation_promoted', 'notify_convocation_demoted',
    -- Matchs
    'correction_window_hours', 'show_crest_in_fixtures',
    'notify_match_changes', 'notify_match_cancelled',
    'notify_match_rescheduled_date', 'notify_match_rescheduled_time',
    -- Composition et vidéo
    'composition_simulation', 'composition_video_autoplay',
    'composition_video_notification_replay', 'notify_composition',
    -- Direct
    'live_substitutions', 'live_formation_changes', 'live_add_players',
    'live_remove_players', 'live_scorers', 'live_assists', 'live_own_goals',
    'live_event_deletion', 'live_restart', 'live_takeover', 'live_pause',
    'live_show_playing_time', 'live_show_bench_counts', 'live_next_out',
    'live_names_only', 'live_journal_expanded', 'live_substitution_colors',
    'notify_live_kickoff', 'notify_live_full_time', 'notify_live_goals',
    'notify_live_goal_us', 'notify_live_goal_them',
    -- Pronostics
    'prediction_close_minutes', 'prediction_reminder_hour',
    'prediction_reminder_lead_minutes', 'notify_prediction_reminder',
    'prediction_points_exact', 'prediction_points_goal_difference',
    'prediction_points_one_score', 'prediction_points_winner',
    'odds_mode', 'odds_draw_factor', 'odds_form_memory_days',
    'odds_h2h_memory_days',
    -- Récompenses et inscriptions
    'motm_self_vote', 'notify_motm_open', 'notify_motm_result',
    'notify_motm_winner', 'notify_badges', 'notify_admin_signups'
  ];
$$;

-- Les statistiques et la météo sont toujours là.
create function private.new_design_fixed_modules() returns text[]
language sql immutable
set search_path to ''
as $$
  select array['statistics', 'weather'];
$$;

create function private.club_has_new_design() returns boolean
language sql stable security definer
set search_path to ''
as $$
  select coalesce((
    select club.nouveau_design
    from public.clubs club
    where club.id = (select private.current_club_id())
  ), false);
$$;

alter function private.new_design_fixed_rules() owner to club_scope;
alter function private.new_design_fixed_modules() owner to club_scope;
alter function private.club_has_new_design() owner to club_scope;
-- Appelées seulement par les fonctions ci-dessous : personne d'autre n'y a droit.
revoke all on function private.new_design_fixed_rules()
  from public, anon, authenticated, service_role;
revoke all on function private.new_design_fixed_modules()
  from public, anon, authenticated, service_role;
revoke all on function private.club_has_new_design()
  from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. Les deux lectures du serveur
-- ---------------------------------------------------------------------------
-- L'interrupteur n'est regardé que si le club a changé cette règle : pour tous
-- les autres, la lecture coûte la même chose qu'avant.
create or replace function private.club_rule(p_key text) returns integer
language sql stable security definer
set search_path to ''
as $$
  select coalesce(
    (
      select rule.value
      from private.club_rules rule
      where rule.key = p_key
        and rule.club_id = (select private.current_club_id())
        and not (
          p_key = any (private.new_design_fixed_rules())
          and private.club_has_new_design()
        )
    ),
    (select catalogue.default_value
     from private.club_rule_catalogue() catalogue
     where catalogue.key = p_key)
  );
$$;

create or replace function private.club_module_enabled(p_key text) returns boolean
language sql stable security definer
set search_path to ''
as $$
  select coalesce(
    (
      select flag.enabled
        or (
          p_key = any (private.new_design_fixed_modules())
          and private.club_has_new_design()
        )
      from private.app_feature_flags flag
      where flag.key = p_key
        and flag.club_id = (select private.current_club_id())
    ),
    true
  );
$$;

-- ---------------------------------------------------------------------------
-- 3. Ce que reçoit l'appli
-- ---------------------------------------------------------------------------
create or replace function public.get_club_rules() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $function$
declare
  v_club_id uuid;
  v_fixed text[] := '{}';
begin
  if not (select private.is_active_profile()) then
    return '[]'::jsonb;
  end if;

  v_club_id := (select private.current_club_id());
  if private.club_has_new_design() then
    v_fixed := private.new_design_fixed_rules();
  end if;

  return coalesce((
    select jsonb_agg(
      jsonb_build_object(
        'key', catalogue.key,
        'label', catalogue.label,
        'description', catalogue.description,
        'unit', catalogue.unit,
        'group', catalogue.group_label,
        'default', catalogue.default_value,
        'min', catalogue.min_value,
        'max', catalogue.max_value,
        'value', coalesce(rule.value, catalogue.default_value)
      )
      order by catalogue.sort_order
    )
    from private.club_rule_catalogue() catalogue
    left join private.club_rules rule
      on rule.key = catalogue.key
     and rule.club_id = v_club_id
     and rule.key <> all (v_fixed)
  ), '[]'::jsonb);
end;
$function$;

create or replace function public.get_club_modules() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $function$
declare
  v_fixed text[] := '{}';
begin
  if not (select private.is_active_profile()) then
    return '{}'::jsonb;
  end if;
  if private.club_has_new_design() then
    v_fixed := private.new_design_fixed_modules();
  end if;

  return (
    select jsonb_object_agg(
      module.key,
      coalesce(flag.enabled, true) or module.key = any (v_fixed)
    )
    from unnest(private.club_module_keys()) as module(key)
    left join private.app_feature_flags flag on flag.key = module.key
  );
end;
$function$;

-- ---------------------------------------------------------------------------
-- 4. Les cotes des matchs à venir, seules valeurs écrites d'avance
-- ---------------------------------------------------------------------------
-- Même recalcul que lorsqu'un administrateur change une règle des cotes.
create function private.recalculate_odds_after_design_change() returns trigger
language plpgsql security definer
set search_path to ''
as $function$
declare
  v_previous_club text := coalesce(current_setting('app.club_id', true), '');
begin
  perform set_config('app.club_id', new.id::text, true);
  if exists (
    select 1 from private.club_rules rule
    where rule.club_id = new.id and rule.key like 'odds\_%'
  ) then
    perform public.recalculate_upcoming_match_odds_v4();
  end if;
  perform set_config('app.club_id', v_previous_club, true);
  return null;
end;
$function$;

alter function private.recalculate_odds_after_design_change() owner to club_scope;
revoke all on function private.recalculate_odds_after_design_change()
  from public, anon, authenticated;

create trigger trg_recalculate_odds_on_design
after update of nouveau_design on public.clubs
for each row when (old.nouveau_design is distinct from new.nouveau_design)
execute function private.recalculate_odds_after_design_change();
