-- Un maillot que le club n'a pas nommé s'appelle « Maillot 1 », plus « Domicile ».
--
-- Décision du 27/12/2026 : il n'y a pas de maillot « à domicile », le premier
-- maillot se met où que l'on joue. Un club qui n'a rien réglé voit donc
-- « Maillot 1 », et le maillot de contraste d'un match entre nous « Maillot 2 »,
-- comme l'appli nomme déjà ceux qu'on ajoute. Un nom choisi par le club, et le
-- maillot figé d'un match déjà joué, ne changent pas.
--
-- Mêmes fonctions que 20261120000000 et 20261223120000 : seuls ces trois noms
-- changent, l'appli a les mêmes (lib/core/club/club_kits.dart).

CREATE OR REPLACE FUNCTION private.match_kit_snapshot_value(p_kits jsonb, p_primary text, p_secondary text, p_slot text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare
  v_slot text := p_slot;
  v_kit jsonb;
  v_body text;
  v_trim text;
  v_label text;
  v_gk_body text;
begin
  if jsonb_typeof(p_kits) = 'array' then
    select elem.value into v_kit
    from jsonb_array_elements(p_kits) as elem(value)
    where elem.value ->> 'slot' = v_slot
    limit 1;
  end if;

  v_body := case v_slot
    when 'france' then coalesce(p_primary, '#1F6FEB')
    when 'orange' then '#FFFFFF'
    else '#1B1F2A'
  end;
  v_trim := case v_slot
    when 'orange' then coalesce(p_primary, '#1F6FEB')
    else coalesce(p_secondary, '#FFFFFF')
  end;
  v_label := case v_slot
    when 'france' then 'Maillot 1'
    when 'orange' then 'Maillot 2'
    when 'blue' then 'Maillot 3'
    else 'Maillot archivé'
  end;
  v_gk_body := case v_slot
    when 'france' then '#168A52'
    when 'orange' then '#F5A300'
    else '#1F6FEB'
  end;
  return jsonb_build_object(
    'slot', v_slot,
    'label', coalesce(v_kit ->> 'label', v_label),
    'body', coalesce(v_kit ->> 'body', v_body),
    'trim', coalesce(v_kit ->> 'trim', v_trim),
    'goalkeeper_body', coalesce(v_kit ->> 'goalkeeper_body', v_gk_body),
    'goalkeeper_trim', coalesce(v_kit ->> 'goalkeeper_trim', '#FFFFFF'),
    'pattern', coalesce(v_kit ->> 'pattern', 'plain'),
    'goalkeeper_pattern', coalesce(v_kit ->> 'goalkeeper_pattern', 'plain'),
    'dress_players', coalesce((v_kit ->> 'dress_players')::boolean, false),
    'archived', coalesce((v_kit ->> 'archived')::boolean, false),
    'enabled', coalesce((v_kit ->> 'enabled')::boolean, true)
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.handle_match_detail_notification_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_token text;
  v_recipients uuid[];
  v_opponent text;
  v_date text;
  v_who text;
  v_jersey text;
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
    -- La fiche du match garde le code du maillot (« france », « orange »…) :
    -- les joueurs doivent lire le nom choisi par le club.
    v_jersey := btrim(coalesce(new.jersey_note, ''));
    v_jersey := coalesce(
      (
        select nullif(btrim(kit.value ->> 'label'), '')
        from public.clubs club
        cross join lateral jsonb_array_elements(
          case when jsonb_typeof(club.kits) = 'array' then club.kits
               else '[]'::jsonb end
        ) as kit(value)
        where club.id = new.club_id
          and kit.value ->> 'slot' = v_jersey
        limit 1
      ),
      case v_jersey
        when 'france' then 'Maillot 1'
        when 'orange' then 'Maillot 2'
        when 'blue' then 'Maillot 3'
      end,
      v_jersey
    );
    v_changes := v_changes || jsonb_build_array(jsonb_build_object(
      'kind', 'match_jersey_changed',
      'title', 'Maillot modifié',
      'message', case
        when v_jersey = '' then 'Plus de consigne de maillot pour ' || v_who || '.'
        else 'Maillot pour ' || v_who || ' : ' || v_jersey || '.'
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
      -- initcap() écrivait « Le Match Du 27/12 Contre As Muret ».
      'message', upper(left(v_who, 1)) || substr(v_who, 2) || ' se jouera '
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
$function$;
