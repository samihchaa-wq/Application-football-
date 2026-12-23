-- Un événement du club (repas, réunion…) créé, déplacé ou supprimé, et un match
-- passé ajouté ou retiré, n'envoyaient aucun signal : les téléphones déjà
-- ouverts gardaient l'ancienne heure ou l'ancien lieu jusqu'au redémarrage de
-- l'application.

drop trigger if exists trg_shared_data_change on public.club_events;
create trigger trg_shared_data_change
after insert or update or delete on public.club_events
for each statement execute function private.signal_shared_data_change();

drop trigger if exists trg_shared_data_change on public.historical_match_scores;
create trigger trg_shared_data_change
after insert or update or delete on public.historical_match_scores
for each statement execute function private.signal_shared_data_change();
