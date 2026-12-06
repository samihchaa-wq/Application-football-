-- Audit N3 : au désistement d'un convoqué, la personne annoncée comme promue
-- était choisie AVANT le recalcul, par position dans la liste d'attente. En
-- mode « ordre d'arrivée », le recalcul classe autrement : l'annonce pouvait
-- désigner la mauvaise personne (la convocation réelle, elle, était juste).
-- Maintenant : on note qui est convoqué avant, on recalcule, puis on annonce
-- la personne devenue convoquée entre-temps.
create or replace function private.handle_convoked_withdrawal(
  p_match_id uuid, p_participant_id uuid, p_actor uuid, p_actor_kind text
) returns uuid
language plpgsql security definer set search_path to ''
as $$
declare
  v_before uuid[];
  v_promoted uuid;
begin
  select coalesce(array_agg(p.season_player_id), '{}') into v_before
  from public.match_sport_participants p
  where p.match_id = p_match_id and p.convocation_status = 'convoked';

  -- Le joueur qui se désiste quitte l'effectif, même s'il y avait été
  -- placé à la main par l'admin.
  update public.match_sport_participants
     set convocation_manual_override = false,
         updated_at = now()
   where id = p_participant_id
     and convocation_manual_override;

  perform private.recompute_match_convocations_internal(p_match_id, false);

  select p.season_player_id into v_promoted
  from public.match_sport_participants p
  where p.match_id = p_match_id
    and p.convocation_status = 'convoked'
    and p.id <> p_participant_id
    and not (p.season_player_id = any (v_before))
  order by p.id
  limit 1;

  return v_promoted;
end;
$$;
