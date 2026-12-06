-- Décision Samih (06/12) : un compte sans aucune connexion pendant 2 ans
-- (au lieu de 3) est supprimé, après un e-mail d'avertissement 30 jours avant
-- (private.inactive_account_notice, inchangé). Un compte inactif depuis plus
-- de 2 ans reçoit donc d'abord l'avertissement, jamais une suppression directe.
create or replace function private.inactive_account_delay() returns interval
language sql immutable
set search_path to ''
as $$ select interval '2 years' $$;
