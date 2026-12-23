-- Deux matchs d'une même saison peuvent porter la même journée : match annulé
-- puis rejoué à une autre date, ou championnat en deux phases qui repart à J1.
-- L'appli le signale (« Déjà utilisée cette saison ») et laisse continuer, mais
-- la base refusait (« Cet élément existe déjà. ») : la règle devient un simple
-- index. La journée proposée d'office reste « la plus haute + 1 ».
drop index if exists public.matches_season_championship_round_uidx;
create index if not exists matches_season_championship_round_idx
  on public.matches (season_id, championship_round)
  where match_type = 'championnat' and championship_round is not null;
