-- La cloche bouge en direct quand une notification est rangée.
--
-- Un message de l'administrateur, reçu par un joueur dont l'application est
-- ouverte et les notifications du téléphone coupées, n'apparaissait qu'au
-- retour dans l'application. L'arrivée dans l'historique envoie maintenant le
-- même petit signal que les autres changements du club, en version légère
-- (« sports ») : la liste des matchs et les statistiques ne sont pas relues.

create or replace function private.signal_shared_data_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile_increment bigint := 0;
  v_sports_increment bigint := 0;
begin
  -- Pendant la suppression d'un club, ses tables se vident en cascade : il
  -- n'y a plus personne à prévenir, ni de club auquel rattacher le signal.
  if not exists (
    select 1 from public.clubs club
    where club.id = (select private.current_club_id())
  ) then
    return null;
  end if;

  if tg_table_schema = 'public' and tg_table_name = 'profiles' then
    v_profile_increment := 1;
  end if;

  if tg_table_schema = 'public' and tg_table_name = any (array[
    'guest_players',
    'match_compositions',
    'match_composition_entries',
    'match_composition_publications',
    'sport_waitlist_entries',
    'match_sport_participants',
    'match_sport_workflows'
  ]) or tg_table_schema = 'private' and tg_table_name = 'notification_history' then
    v_sports_increment := 1;
  end if;

  insert into public.shared_data_change_signals(
    key,
    revision,
    profile_revision,
    sports_revision,
    updated_at
  )
  values ('global', 1, 1, 1, now())
  on conflict (club_id, key) do update
  set revision = public.shared_data_change_signals.revision + 1,
      profile_revision =
        public.shared_data_change_signals.profile_revision
        + v_profile_increment,
      sports_revision =
        public.shared_data_change_signals.sports_revision
        + v_sports_increment,
      updated_at = excluded.updated_at;
  return null;
end;
$$;

drop trigger if exists trg_shared_data_change on private.notification_history;
create trigger trg_shared_data_change
after insert on private.notification_history
for each statement execute function private.signal_shared_data_change();
