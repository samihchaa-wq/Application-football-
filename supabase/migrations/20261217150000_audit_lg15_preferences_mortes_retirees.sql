-- Audit de logique du 06/12/2026 : LG15.
-- Deux préférences joueur existaient en base sans rien commander
-- (notify_prediction_open, notify_match_reminders) : aucun envoi ne les lit
-- et l'appli ne les propose plus. Elles sont supprimées, ainsi que l'ancienne
-- fonction update_my_app_preferences (déjà retirée aux comptes connectés) qui
-- les écrivait.
--
-- Les notifications « buts en direct » sont déjà au choix de chaque joueur :
-- il s'abonne match par match depuis la fiche du match (cloche du Live).
-- L'interrupteur du club (notify_live_goals) reste le coupe-circuit général.
begin;

drop function public.update_my_app_preferences(boolean, boolean, boolean);

CREATE OR REPLACE FUNCTION public.guard_sensitive_profile_fields()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor_id uuid := (select private.uid());
  old_protected jsonb;
  new_protected jsonb;
  editable constant text[] := array[
    'first_name','last_name','surnom','photo_url','updated_at',
    'notify_prediction_reminders',
    'notify_motm_vote','notify_convocation','notify_composition','notify_badges',
    'password_set','must_change_password',
    -- Consentement : écrit seulement par public.accept_terms (aucun droit
    -- de modification directe de ces colonnes pour authenticated).
    'terms_version','terms_accepted_at','age_confirmation'
  ];
begin
  if actor_id is null then
    return new;
  end if;
  if public.is_match_staff() then
    return new;
  end if;
  if actor_id is distinct from old.id then
    raise exception 'Un utilisateur ne peut modifier que son propre profil.'
      using errcode = '42501';
  end if;

  old_protected := to_jsonb(old) - editable;
  new_protected := to_jsonb(new) - editable;

  if new_protected is distinct from old_protected then
    raise exception 'Certaines informations du profil ne peuvent être changées que par un administrateur.'
      using errcode = '42501';
  end if;
  return new;
end;
$function$;

alter table public.profiles
  drop column notify_prediction_open,
  drop column notify_match_reminders;

commit;
