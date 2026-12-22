-- Modification d'un match : on ne prévient que pour le prochain match du club.
--
-- Demande d'un membre d'AS Grinta (22/12/2026) : modifier une rencontre de
-- janvier envoyait une notification inutile un mois à l'avance. Désormais
-- adresse, maillot, rendez-vous et domicile/extérieur ne notifient que si le
-- match modifié est le premier match à venir de son club. Les reports et
-- annulations gardent leur propre notification (inchangée). Seule la fonction
-- est remplacée (déclencheur, droits et propriétaire inchangés).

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
  -- Seul le prochain match du club prévient : si un autre match à venir du
  -- même club commence avant celui-ci, on ne notifie pas.
  if exists (
    select 1
    from public.matches other
    where other.club_id = new.club_id
      and other.id <> new.id
      and other.status = 'a_venir'
      and other.kickoff_at > now()
      and other.kickoff_at < new.kickoff_at
  ) then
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
