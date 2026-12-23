-- La fin de saison automatique attend les résultats des derniers matchs.
--
-- Avant : dans la nuit du 1er juillet, la saison se finissait toute seule et
-- annulait les matchs « jamais validés ». Un match joué le 27 ou le 30 juin,
-- dont l'admin n'avait pas encore saisi le résultat, était donc annulé au
-- matin : résultat impossible à saisir, points de pronostics perdus, sans
-- retour possible.
--
-- Maintenant : tant qu'un match joué depuis moins de 14 jours n'a pas de
-- résultat, la saison reste ouverte et la tâche repasse la nuit suivante. La
-- règle d'origine ne change pas : au bout de ces 14 jours, un match jamais
-- validé est annulé et la saison se finit.

-- L'heure devient un paramètre, comme dans les autres tâches : le 1er juillet
-- se teste sans l'attendre. L'appel planifié, sans paramètre, ne change pas.

drop function private.archive_ended_seasons();

create function private.archive_ended_seasons(p_now timestamptz default now())
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_season record;
  v_count integer := 0;
begin
  for v_season in
    select season.id, season.name
    from public.seasons season
    where season.status = 'open'
      and season.ends_on < (p_now at time zone 'Europe/Paris')::date
      and not exists (
        select 1
        from public.matches waiting
        where waiting.season_id = season.id
          and waiting.status = 'a_venir'
          and (
            waiting.match_date > season.ends_on
            or waiting.kickoff_at > p_now - interval '14 days'
          )
      )
    order by season.starts_on
  loop
    begin
      update public.seasons
      set status = 'archived'
      where id = v_season.id
        and status = 'open';
      v_count := v_count + 1;
    exception when others then
      raise warning 'Fin de saison automatique reportée pour % : % (%)',
        v_season.name, sqlerrm, sqlstate;
    end;
  end loop;
  return v_count;
end;
$$;

alter function private.archive_ended_seasons(timestamptz) owner to club_scope;
revoke all on function private.archive_ended_seasons(timestamptz) from public, anon, authenticated;

comment on function private.archive_ended_seasons(timestamptz) is
  'Finit toute seule les saisons ouvertes dont la date de fin (30 juin) est passée, sauf s''il reste un match à venir après cette date ou un match joué depuis moins de 14 jours sans résultat.';
