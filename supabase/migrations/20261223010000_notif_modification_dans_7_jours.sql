-- Modification d'un match : pas de notification si le match est dans plus de 7 jours.
--
-- Demande d'un membre d'AS Grinta (22/12/2026) : modifier une rencontre de
-- janvier envoyait une notification inutile un mois à l'avance. Adresse,
-- maillot, rendez-vous et domicile/extérieur ne notifient donc que si le
-- match a lieu dans les 7 jours. Tous les matchs de cette période préviennent
-- (pas seulement le prochain). Annulations et reports suivent la même règle :
-- avant, ils dépendaient de la fenêtre d'ouverture réglable par club (1 à 21
-- jours). Un report prévient si l'ancienne ou la nouvelle date est dans les 7
-- jours (ex. match de janvier avancé à cette semaine).
-- Seules les fonctions sont remplacées (déclencheurs, droits et propriétaires inchangés).

create or replace function private.handle_match_detail_notification_change()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_token text;
  v_recipients uuid[];
  v_opponent text;
  v_date text;
  v_who text;
  v_kind text;
  v_title text;
  v_message text;
  v_changes jsonb := '[]'::jsonb;
  v_change jsonb;
begin
  -- Seul un match à venir, dont le coup d'envoi n'est pas passé, prévient.
  if new.status is distinct from 'a_venir'
     or new.kickoff_at is null
     or new.kickoff_at <= now() then
    return new;
  end if;
  -- Création du match : l'appli crée la ligne puis y écrit adresse, maillot
  -- et rendez-vous dans la même opération. Ce n'est pas une modification
  -- (les joueurs reçoivent déjà « Disponibilité ») : on ne prévient pas.
  -- Dans la transaction de création, created_at vaut exactement now().
  if old.created_at = now() then
    return new;
  end if;
  -- Un report ou une annulation a déjà sa propre notification.
  if old.kickoff_at is distinct from new.kickoff_at
     or old.status is distinct from new.status then
    return new;
  end if;
  -- Match à plus de 7 jours : trop tôt pour prévenir, aucune notification.
  if new.kickoff_at > now() + interval '7 days' then
    return new;
  end if;
  if private.is_feature_enabled('notifications_paused') then
    return new;
  end if;

  select opponent.name into v_opponent
  from public.opponents opponent
  where opponent.id = new.opponent_id;

  v_date := to_char(new.kickoff_at at time zone 'Europe/Paris', 'DD/MM');
  v_who := case
    when v_opponent is null then 'le match entre nous du ' || v_date
    else 'le match du ' || v_date || ' contre ' || v_opponent
  end;

  if old.address is distinct from new.address then
    v_changes := v_changes || jsonb_build_array(jsonb_build_object(
      'kind', 'match_address_changed',
      'title', 'Adresse du match modifiée',
      'message', case
        when nullif(btrim(coalesce(new.address, '')), '') is null
          then 'L’adresse de ' || v_who || ' a été retirée.'
        else 'Nouvelle adresse pour ' || v_who || ' : '
          || btrim(new.address) || '.'
      end
    ));
  end if;

  if old.jersey_note is distinct from new.jersey_note then
    v_changes := v_changes || jsonb_build_array(jsonb_build_object(
      'kind', 'match_jersey_changed',
      'title', 'Maillot modifié',
      'message', case
        when nullif(btrim(coalesce(new.jersey_note, '')), '') is null
          then 'Plus de consigne de maillot pour ' || v_who || '.'
        else 'Maillot pour ' || v_who || ' : '
          || btrim(new.jersey_note) || '.'
      end
    ));
  end if;

  if old.meeting_at is distinct from new.meeting_at then
    v_changes := v_changes || jsonb_build_array(jsonb_build_object(
      'kind', 'match_meeting_changed',
      'title', 'Heure de rendez-vous modifiée',
      'message', case
        when new.meeting_at is null
          then 'Plus d’heure de rendez-vous pour ' || v_who || '.'
        else 'Rendez-vous à '
          || private.match_notification_time_label(new.meeting_at)
          || ' pour ' || v_who || '.'
      end
    ));
  end if;

  if old.location is distinct from new.location then
    v_changes := v_changes || jsonb_build_array(jsonb_build_object(
      'kind', 'match_location_changed',
      'title', 'Domicile ou extérieur modifié',
      'message', initcap(v_who) || ' se jouera '
        || case new.location
             when 'domicile' then 'à domicile'
             else 'à l’extérieur'
           end || '.'
    ));
  end if;

  if jsonb_array_length(v_changes) = 0 then
    return new;
  end if;

  select array_agg(profile.id order by profile.id)
  into v_recipients
  from public.profiles profile
  where profile.status = 'active'
    and exists (
      select 1
      from public.match_sport_participants participant
      join public.season_players player on player.id = participant.season_player_id
      where participant.match_id = new.id
        and (participant.is_eligible or player.is_coach)
        and player.profile_id = profile.id
    );

  if v_recipients is null or cardinality(v_recipients) = 0 then
    return new;
  end if;

  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';

  if v_token is null then
    return new;
  end if;

  for v_change in select value from jsonb_array_elements(v_changes)
  loop
    perform private.http_post(
      url := private.edge_function_url('send-push'),
      body := jsonb_build_object(
        'kind', 'custom',
        'log_kind', v_change ->> 'kind',
        'match_id', new.id,
        'profile_ids', to_jsonb(v_recipients),
        'title', v_change ->> 'title',
        'message', v_change ->> 'message',
        'url', 'matches/' || new.id || '/lineup?section=info'
      ),
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-push-token', v_token
      ),
      timeout_milliseconds := 10000
    );
  end loop;

  return new;
exception when others then
  -- L'envoi ne doit jamais faire échouer la modification du match.
  return new;
end;
$$;

create or replace function private.handle_match_notification_change() returns trigger
    language plpgsql security definer
set search_path to ''
as $$
declare
  v_in_old_window boolean := false;
  v_date_changed boolean := false;
  v_old_opens_at timestamptz;
  v_mode text := 'automatic';
  v_new_opens_at timestamptz;
  v_new_state public.sport_availability_state;
  v_notify boolean;
begin
  -- Règle de notification : un match à plus de 7 jours ne prévient pas.
  -- Un report prévient si l'ancienne ou la nouvelle date est dans les 7 jours.
  v_notify := (old.kickoff_at > now() and old.kickoff_at <= now() + interval '7 days')
    or (new.kickoff_at > now() and new.kickoff_at <= now() + interval '7 days');
  select workflow.availability_opens_at, workflow.availability_schedule_mode
  into v_old_opens_at, v_mode
  from public.match_sport_workflows workflow
  where workflow.match_id = old.id;

  v_old_opens_at := coalesce(v_old_opens_at, private.match_features_open_at(old.kickoff_at));
  v_mode := coalesce(v_mode, 'automatic');

  if old.kickoff_at is not null then
    v_in_old_window := now() >= v_old_opens_at and now() < old.kickoff_at;
  end if;

  if old.status = 'a_venir'
     and new.status = 'annule'
     and old.kickoff_at > now()
     and old.kickoff_at <= now() + interval '7 days' then
    if not private.is_feature_enabled('notifications_paused') then
      perform public.internal_push_notify('match_cancelled', new.id);
    end if;
    return new;
  end if;

  if old.status = 'a_venir'
     and new.status = 'a_venir'
     and old.kickoff_at is distinct from new.kickoff_at
     and new.kickoff_at is not null
     and v_in_old_window then
    v_date_changed := (old.kickoff_at at time zone 'Europe/Paris')::date
      is distinct from (new.kickoff_at at time zone 'Europe/Paris')::date;

    if v_date_changed then
      if v_mode = 'automatic' then
        v_new_opens_at := private.match_features_open_at(new.kickoff_at);
      else
        v_new_opens_at := v_old_opens_at;
        if v_new_opens_at >= new.kickoff_at then
          v_mode := 'automatic';
          v_new_opens_at := private.match_features_open_at(new.kickoff_at);
        end if;
      end if;

      v_new_state := case
        when now() >= new.kickoff_at then 'closed'::public.sport_availability_state
        when now() >= v_new_opens_at then 'open'::public.sport_availability_state
        else 'pending'::public.sport_availability_state
      end;

      update public.match_sport_participants participant
      set availability_status = 'no_response',
          availability_comment_private = null,
          availability_updated_at = null,
          availability_updated_by = null,
          convocation_status = 'not_applicable',
          convocation_manual_override = false,
          waitlist_recommended_not_convoked = false,
          waitlist_turn_should_consume = false,
          updated_at = now()
      where participant.match_id = new.id
        and participant.season_player_id is not null
        and (
          participant.is_eligible
          or private.participant_is_coach(participant.season_player_id)
        );

      update public.match_sport_workflows workflow
      set availability_opens_at = v_new_opens_at,
          availability_schedule_mode = v_mode,
          availability_state = v_new_state,
          availability_opened_at = case
            when v_new_state = 'open' then coalesce(workflow.availability_opened_at, now())
            else null
          end,
          convocation_state = 'published',
          convocation_published_at = now(),
          convocation_version = workflow.convocation_version + 1,
          updated_at = now()
      where workflow.match_id = new.id;

      delete from public.push_notification_log
      where match_id = new.id and kind = 'prediction_j5';

      if v_notify and not private.is_feature_enabled('notifications_paused') then
        insert into public.push_notification_log(match_id, kind, sent_at)
        values (new.id, 'match_rescheduled_date', now())
        on conflict (match_id, kind) do update set sent_at = excluded.sent_at;
        perform public.internal_push_notify('match_rescheduled_date', new.id);
      end if;
    else
      if v_notify and not private.is_feature_enabled('notifications_paused') then
        perform public.internal_push_notify('match_rescheduled_time', new.id);
      end if;
    end if;
  elsif old.status = 'a_venir'
     and new.status = 'a_venir'
     and old.kickoff_at is distinct from new.kickoff_at
     and new.kickoff_at is not null
     and v_notify
     and not private.is_feature_enabled('notifications_paused') then
    -- Hors fenêtre d'ouverture du club mais dans les 7 jours (ex. match de
    -- janvier avancé à cette semaine) : on prévient, sans toucher au workflow.
    if (old.kickoff_at at time zone 'Europe/Paris')::date
       is distinct from (new.kickoff_at at time zone 'Europe/Paris')::date then
      insert into public.push_notification_log(match_id, kind, sent_at)
      values (new.id, 'match_rescheduled_date', now())
      on conflict (match_id, kind) do update set sent_at = excluded.sent_at;
      perform public.internal_push_notify('match_rescheduled_date', new.id);
    else
      perform public.internal_push_notify('match_rescheduled_time', new.id);
    end if;
  end if;

  return new;
end;
$$;
