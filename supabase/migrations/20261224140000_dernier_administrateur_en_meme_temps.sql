-- Deux administrateurs qui se retirent leurs droits au même instant (ou qui
-- suppriment leur compte en même temps) : chacun voyait encore l'autre en
-- place, et le club se retrouvait sans personne pour le gérer.
--
-- Le second attend maintenant la fin du premier, puis il est refusé comme
-- n'importe quel dernier administrateur. Le reste de la règle ne change pas
-- (voir 20261214000000).
create or replace function private.guard_last_club_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Exceptions : remise à zéro de la démo, comptes de démo, et réglage de
  -- session explicite pour les tests d'intégration (jamais posé par l'appli).
  if coalesce(current_setting('pf.demo_reset', true), '') = 'on'
     or coalesce(current_setting('pf.skip_last_admin_guard', true), '') = 'on'
     or private.is_demo_profile(old.id) then
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  if old.role = 'admin' and old.status = 'active'
     and (
       tg_op = 'DELETE'
       or new.role is distinct from 'admin'
       or new.status is distinct from 'active'
       or new.club_id is distinct from old.club_id
     )
     -- Suppression du club entier : le club n'existe déjà plus.
     and exists (select 1 from public.clubs club where club.id = old.club_id)
  then
    -- Un départ d'administrateur à la fois par club : la lecture qui suit voit
    -- donc le départ précédent.
    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended('club_admins:' || old.club_id::text, 0)
    );

    -- Seul membre du club : il garde le droit d'effacer son compte (RGPD).
    if exists (
         select 1 from public.profiles member
         where member.club_id = old.club_id and member.id <> old.id
       )
       and not exists (
         select 1
         from public.profiles other
         where other.club_id = old.club_id
           and other.id <> old.id
           and other.role = 'admin'
           and other.status = 'active'
       ) then
      raise exception 'Un club doit garder au moins un administrateur actif.'
        using errcode = '23514';
    end if;
  end if;

  return case when tg_op = 'DELETE' then old else new end;
end;
$$;
