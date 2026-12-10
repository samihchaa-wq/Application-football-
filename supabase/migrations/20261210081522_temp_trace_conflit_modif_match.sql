-- TEMPORAIRE : trace (journal Postgres, non transactionnel) l'auteur et le client
-- des refus de conflit de modification de match (40001), pour identifier la
-- boucle d'erreurs en prod du 09-10/12. À retirer par la migration suivante.
create or replace function public.admin_update_match_complete_v3(
  p_match_id uuid, p_season_id uuid, p_opponent_id uuid, p_match_date date,
  p_match_time time without time zone, p_location text, p_status text,
  p_win numeric, p_draw numeric, p_loss numeric,
  p_expected_updated_at timestamp with time zone,
  p_squad_size_limit integer default null,
  p_address text default null,
  p_remember_address_as_default boolean default false,
  p_match_type text default 'championnat',
  p_jersey_note text default null,
  p_meeting_at timestamp with time zone default null,
  p_availability_schedule_mode text default null,
  p_availability_opens_at timestamp with time zone default null
) returns boolean
language plpgsql security definer set search_path to ''
as $function$
declare
  v_updated boolean;
  v_schedule jsonb;
begin
  if not private.is_admin() then
    raise exception 'Active administrator role required' using errcode = '42501';
  end if;

  begin
    v_updated := public.admin_update_match_complete_v2(
      p_match_id, p_season_id, p_opponent_id, p_match_date, p_match_time,
      p_location, p_status, p_win, p_draw, p_loss, p_expected_updated_at,
      p_squad_size_limit, p_address, p_remember_address_as_default,
      p_match_type, p_jersey_note, p_meeting_at
    );
  exception when sqlstate '40001' then
    raise log 'TRACE_CONFLIT_MATCH uid=% match=% expected=% headers=%',
      (select private.uid()), p_match_id, p_expected_updated_at,
      left(coalesce(current_setting('request.headers', true), ''), 600);
    raise;
  end;

  if v_updated is distinct from true then
    return false;
  end if;

  if p_availability_schedule_mode is not null then
    v_schedule := private.sync_match_sport_workflow_v2(
      p_match_id, p_availability_schedule_mode, p_availability_opens_at
    );
    insert into private.sport_admin_audit_log(
      match_id, action, actor_profile_id, metadata
    ) values (
      p_match_id, 'set_availability_schedule', (select private.uid()),
      jsonb_build_object(
        'mode', v_schedule ->> 'availability_schedule_mode',
        'availability_opens_at', v_schedule ->> 'availability_opens_at',
        'source', 'match_edit'
      )
    );
    perform private.process_sport_availability_notifications(now());
  end if;

  return true;
end;
$function$;
