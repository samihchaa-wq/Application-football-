-- Un « Match entre nous » changé de jour ou d'heure ne prévenait personne : les
-- joueurs venaient à l'ancien horaire, et leurs réponses (présent, absent)
-- restaient valables pour la nouvelle date.
--
-- PostgreSQL ne réveille un déclencheur « update of kickoff_at » que si la
-- requête nomme cette colonne. La modification d'un match entre nous n'écrit
-- que match_date et match_time ; kickoff_at en est déduit ensuite. Le
-- déclencheur écoute donc aussi ces deux colonnes. Sa fonction compare
-- l'ancien et le nouvel horaire : rien ne part quand il n'a pas bougé.
create or replace trigger trg_notification_match_changes
after update of status, kickoff_at, match_date, match_time on public.matches
for each row execute function private.handle_match_notification_change();
