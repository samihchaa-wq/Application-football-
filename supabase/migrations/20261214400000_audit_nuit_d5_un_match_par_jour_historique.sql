-- Audit de nuit D5 : la règle « un seul match par jour » n'était appliquée
-- qu'aux matchs du calendrier. Un match passé saisi à la main pouvait avoir
-- la même date qu'un autre match de l'historique du club. Même règle, même
-- phrase. Les imports en masse et la copie de l'ancienne appli ne sont pas
-- concernés : ils reprennent des archives réelles telles quelles.

create or replace function private.refuse_second_historical_match_same_day()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  -- Import en masse, copie de l'ancienne appli, scripts : pas de connexion
  -- utilisateur, les archives sont reprises telles quelles.
  if current_setting('app.historical_import_bulk', true) = 'yes'
     or (select auth.uid()) is null then
    return new;
  end if;
  if exists (
    select 1
    from public.historical_match_scores existing
    where existing.club_id = new.club_id
      and existing.match_date = new.match_date
      and existing.id is distinct from new.id
  ) then
    raise exception 'Un match est déjà prévu ce jour-là pour ton club. Un seul match par jour est possible pour le moment.'
      using errcode = '22023';
  end if;
  return new;
end;
$$;

revoke all on function private.refuse_second_historical_match_same_day() from public;

create trigger historical_match_scores_one_per_day
before insert on public.historical_match_scores
for each row execute function private.refuse_second_historical_match_same_day();
