-- Fin de saison automatique le 1er juillet.
--
-- Règle validée par Samih le 14/12/2026 : l'admin peut finir la saison avant ;
-- sinon l'appli la finit toute seule dès que sa date de fin (30 juin) est
-- passée. Chaque nuit, pour chaque club, toute saison encore ouverte dont la
-- fin est passée passe à « archived », comme avec le bouton « Finir la saison »
-- (mêmes déclencheurs : classement figé, bilan de saison, matchs jamais
-- validés annulés).
--
-- Deux garde-fous, pour ne rien casser :
--   * une saison qui a encore un match à venir après sa date de fin n'est pas
--     finie toute seule (il serait annulé) ;
--   * si l'archivage est refusé (par exemple fenêtre de correction d'un match
--     encore ouverte), la saison est simplement reprise la nuit suivante.

create or replace function private.archive_ended_seasons()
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
      and season.ends_on < current_date
      and not exists (
        select 1
        from public.matches upcoming
        where upcoming.season_id = season.id
          and upcoming.status = 'a_venir'
          and upcoming.match_date > season.ends_on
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

revoke all on function private.archive_ended_seasons() from public, anon, authenticated;
alter function private.archive_ended_seasons() owner to club_scope;

comment on function private.archive_ended_seasons() is
  'Finit toute seule les saisons ouvertes dont la date de fin (30 juin) est passée, sauf s''il reste un match à venir après cette date.';

select cron.schedule(
  'archive-ended-seasons',
  '10 4 * * *',
  $$select private.run_for_each_club('select private.archive_ended_seasons()')$$
);
