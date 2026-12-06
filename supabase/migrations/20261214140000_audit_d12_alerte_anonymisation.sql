-- Audit D12 : si l'anonymisation d'un joueur échoue à la suppression de son
-- compte, une alerte « À faire » est créée pour l'éditeur (jusqu'ici, seul un
-- avertissement dans les journaux). Le reste de la fonction est identique à
-- 20261203020000_protection_comptes_demo.sql.

alter table private.payment_alerts
  drop constraint payment_alerts_kind_check;
alter table private.payment_alerts
  add constraint payment_alerts_kind_check
  check (kind in ('dispute', 'refund_unmatched', 'payment_failed', 'sync_failed',
                  'anonymization_failed', 'other'));

create or replace function private.prepare_profile_for_hard_deletion(p_profile_id uuid)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_player_id uuid;
begin
  if p_profile_id is null then
    raise exception 'Profile id is required' using errcode = '22023';
  end if;
  if p_profile_id = '00000000-0000-0000-0000-000000000001'::uuid then
    raise exception 'Technical profile cannot be deleted' using errcode = '22023';
  end if;
  -- Comptes de démonstration : partagés entre prospects, jamais supprimés
  -- depuis l'application (remis à neuf chaque nuit par le script de démo).
  if private.is_demo_profile(p_profile_id)
     and coalesce(current_setting('pf.demo_reset', true), '') <> 'on' then
    raise exception 'Les comptes de démonstration ne peuvent pas être supprimés.'
      using errcode = '42501';
  end if;

  -- Le joueur reste dans l'historique du club sous le nom « Ancien joueur »
  -- (politique de confidentialité), sa photo est effacée. Un échec ici ne
  -- doit jamais empêcher l'effacement du compte : l'éditeur peut alors
  -- anonymiser le joueur à la main (private.anonymize_player).
  for v_player_id in
    select distinct linked.player_id
    from (
      select profile.player_id from public.profiles profile
      where profile.id = p_profile_id and profile.player_id is not null
      union
      select season_player.player_id from public.season_players season_player
      where season_player.profile_id = p_profile_id
    ) linked
  loop
    begin
      perform private.rename_player_everywhere(v_player_id, 'anonymous');
      update public.season_players set photo_url = null
      where player_id = v_player_id and photo_url is not null;
    exception when others then
      raise warning 'Joueur % non anonymisé : % (%)', v_player_id, sqlerrm, sqlstate;
      -- Alerte « À faire » pour l'éditeur (anonymisation à la main). Elle
      -- ne doit jamais, à son tour, empêcher l'effacement du compte.
      begin
        insert into private.payment_alerts (kind, stripe_object_id, message)
        values (
          'anonymization_failed',
          'anonymize:' || v_player_id::text,
          left('Joueur ' || v_player_id::text || ' non anonymisé à la suppression du compte ('
            || sqlstate || '). À faire : select private.anonymize_player(''' || v_player_id::text
            || ''');', 500)
        )
        on conflict (stripe_object_id) do update
          set updated_at = now(), resolved_at = null, resolved_by = null;
      exception when others then
        raise warning 'Alerte anonymisation impossible pour % : %', v_player_id, sqlerrm;
      end;
    end;
  end loop;

  -- Données propres au compte : effacées.
  delete from public.sport_availability_notification_events
  where profile_id = p_profile_id;
  delete from public.match_sport_motm_votes
  where voter_profile_id = p_profile_id;

  -- Traces d'auteur : vidées (« compte supprimé »).
  perform set_config('as_grinta.allow_postmatch_composition_write', 'on', true);

  update private.sport_admin_audit_log set actor_profile_id = null
  where actor_profile_id = p_profile_id;
  update public.guest_players set created_by = null where created_by = p_profile_id;
  update public.guest_players set updated_by = null where updated_by = p_profile_id;
  update public.match_composition_publications set published_by = null
  where published_by = p_profile_id;
  update public.match_compositions set last_modified_by = null
  where last_modified_by = p_profile_id;
  update public.match_compositions set published_by = null
  where published_by = p_profile_id;
  update public.match_sport_finalization_versions set created_by = null
  where created_by = p_profile_id;
  update public.match_sport_finalizations set validated_by = null
  where validated_by = p_profile_id;
  update public.match_sport_finalizations set corrected_by = null
  where corrected_by = p_profile_id;
  update public.match_sport_workflows set created_by = null where created_by = p_profile_id;
  update public.match_sport_workflows set updated_by = null where updated_by = p_profile_id;
  update public.sport_waitlist_entries set created_by = null where created_by = p_profile_id;
  update public.sport_waitlist_entries set updated_by = null where updated_by = p_profile_id;
  update public.match_live_events set created_by = null where created_by = p_profile_id;
  update public.match_live_sessions set updated_by = null where updated_by = p_profile_id;
  update public.matches set created_by = null where created_by = p_profile_id;
end;
$$;
