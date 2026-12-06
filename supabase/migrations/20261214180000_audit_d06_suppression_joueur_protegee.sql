-- Audit D06 (PJ-8) : un joueur qui a déjà de l'historique ne peut plus être
-- supprimé définitivement par un compte connecté.
--
-- Avant : « Supprimer » effaçait aussi ses buts, ses clean sheets et ses
-- présences, donc réécrivait les classements passés.
-- Maintenant : la base refuse, et propose « Archiver » (le joueur sort de
-- l'effectif sans rien effacer). Les suppressions en cascade (suppression
-- d'un club, d'un compte) et les opérations de maintenance ne sont pas
-- concernées.

create or replace function private.guard_season_player_delete()
returns trigger
language plpgsql security definer
set search_path to ''
as $$
begin
  if pg_trigger_depth() = 1 and current_user = 'authenticated' then
    if exists (select 1 from public.match_player_stats stat where stat.season_player_id = old.id)
       or exists (select 1 from public.match_man_of_match motm where motm.season_player_id = old.id)
       or exists (
         select 1
         from public.match_sport_participants participant
         join public.matches match on match.id = participant.match_id
         where participant.season_player_id = old.id
           and match.status <> 'a_venir'
       ) then
      raise exception 'Ce joueur a déjà des matchs ou des statistiques : il ne peut pas être supprimé. Utilise « Archiver » pour le sortir de l’effectif sans rien effacer.'
        using errcode = '23503';
    end if;
  end if;
  return old;
end;
$$;

revoke all on function private.guard_season_player_delete() from public, anon, authenticated;

drop trigger if exists guard_season_player_delete on public.season_players;
create trigger guard_season_player_delete
  before delete on public.season_players
  for each row execute function private.guard_season_player_delete();
