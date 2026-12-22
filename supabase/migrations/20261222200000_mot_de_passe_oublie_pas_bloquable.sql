-- « Mot de passe oublié » : plus bloquable par un tiers pendant 1 h.
--
-- Avant : 3 demandes par heure et par adresse e-mail. Quelqu'un qui envoyait
-- 3 demandes sur l'adresse d'un joueur l'empêchait de recevoir son lien
-- pendant 1 h (défaut 8 du chantier du 21/12).
-- Maintenant : 1 e-mail toutes les 3 minutes par adresse. Une demande refusée
-- n'est pas comptée : le blocage ne dure jamais plus de 3 minutes après le
-- dernier e-mail réellement envoyé. Le plafond par réseau (30 par heure) et le
-- plafond global quotidien (consume_email_quota) sont inchangés : on ne peut
-- pas inonder une boîte (20 e-mails par heure au plus).
-- La fonction sert aussi à la confirmation d'e-mail (clé par compte) : même
-- règle. CREATE OR REPLACE garde les droits (réservée à la clé de service).
create or replace function public.consume_email_rate_limit(p_origin_hash text, p_email_hash text)
returns boolean
language plpgsql security definer
set search_path to ''
as $$
declare
  v_origin integer;
  v_email integer;
begin
  if p_origin_hash is null or p_origin_hash !~ '^[0-9a-f]{64}$'
     or p_email_hash is null or p_email_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid hash' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_origin_hash, 1)
  );

  delete from private.email_attempts where attempted_at < now() - interval '24 hours';

  select count(*)::integer into v_origin
  from private.email_attempts
  where kind = 'origin' and key_hash = p_origin_hash
    and attempted_at >= now() - interval '1 hour';

  select count(*)::integer into v_email
  from private.email_attempts
  where kind = 'email' and key_hash = p_email_hash
    and attempted_at >= now() - interval '3 minutes';

  if v_origin >= 30 or v_email >= 1 then
    return false;
  end if;

  insert into private.email_attempts (kind, key_hash)
  values ('origin', p_origin_hash), ('email', p_email_hash);
  return true;
end;
$$;
