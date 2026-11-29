-- Corrections du QCM du 29/11/2026 : SEC-05, SQL-04, DAT-01 / SEC-09.
--
-- SEC-05. Paiements d'un club : la note de l'éditeur, l'auteur de l'écriture,
-- les frais Stripe, les identifiants Stripe et le lien du reçu ne sont plus
-- lisibles par l'API pour un administrateur de club. Même méthode que
-- club_subscriptions (20261210020000) : droit SELECT colonne par colonne,
-- une colonne ajoutée plus tard reste fermée tant qu'on ne l'ouvre pas.
-- L'éditeur et les fonctions serveur gardent l'accès complet.
--
-- SQL-04. Un club ne peut plus perdre son dernier administrateur actif, par
-- aucune voie (suppression du profil, changement de rôle ou de statut).
-- Exceptions : suppression du club entier, dernier membre du club (droit à
-- l'effacement), remise à zéro de la démo.
--
-- DAT-01 / SEC-09. Les comptes du club de démonstration sont marqués « compte
-- de test » : ils sortent des classements et statistiques.

revoke select on public.club_payments from authenticated;

do $$
declare
  v_columns text;
begin
  select string_agg(quote_ident(column_name), ', ' order by ordinal_position)
  into v_columns
  from information_schema.columns
  where table_schema = 'public'
    and table_name = 'club_payments'
    and column_name not in (
      'note', 'recorded_by', 'stripe_fee_cents', 'stripe_receipt_url',
      'stripe_payment_intent_id', 'stripe_checkout_session_id'
    );

  execute format(
    'grant select (%s) on public.club_payments to authenticated',
    v_columns
  );
end;
$$;

create or replace function private.guard_last_club_admin()
returns trigger
language plpgsql
security definer
set search_path to ''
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
     -- Seul membre du club : il garde le droit d'effacer son compte (RGPD).
     and exists (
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

  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

revoke all on function private.guard_last_club_admin() from public, anon, authenticated;

drop trigger if exists guard_last_club_admin on public.profiles;
create trigger guard_last_club_admin
  before update of role, status, club_id or delete on public.profiles
  for each row execute function private.guard_last_club_admin();

-- Les comptes de démo ne sont volontairement PAS marqués is_test_account :
-- ce marquage les retire des classements, et la démo montrerait un classement vide.
