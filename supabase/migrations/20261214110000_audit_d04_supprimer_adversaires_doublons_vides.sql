-- D04 (suite) : supprime les adversaires en double qui ne servent à rien.
-- Un adversaire n'est supprimé que si :
--   * aucun match et aucun score historique ne s'y rattache ; ET
--   * un autre adversaire du même club porte le même nom (sans tenir compte
--     des majuscules ni des espaces autour) et soit est utilisé, soit a un
--     identifiant plus petit (on garde donc toujours un seul exemplaire).
-- Aucun match n'est modifié : ceux des saisons archivées sont verrouillés et
-- ne doivent pas être touchés. Un doublon dont les deux fiches ont des matchs
-- (cas « ES Trois Chênes ») est laissé tel quel, à traiter séparément.

delete from public.opponents o
where not exists (select 1 from public.matches m where m.opponent_id = o.id)
  and not exists (
    select 1 from public.historical_match_scores h where h.opponent_id = o.id
  )
  and exists (
    select 1
    from public.opponents k
    where k.id <> o.id
      and k.club_id is not distinct from o.club_id
      and lower(btrim(k.name)) = lower(btrim(o.name))
      and (
        exists (select 1 from public.matches m where m.opponent_id = k.id)
        or exists (
          select 1 from public.historical_match_scores h where h.opponent_id = k.id
        )
        or k.id < o.id
      )
  );
