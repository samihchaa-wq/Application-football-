-- Limite d'e-mails par réseau : 10 -> 30 par heure.
--
-- Avant : 10 demandes par heure et par adresse réseau (confirmer son e-mail,
-- mot de passe oublié). Un club qui s'installe ensemble (même Wi-Fi au
-- vestiaire, même box, même antenne 4G) était bloqué au 11e joueur pendant
-- une heure. Le parcours d'inscription « rejoindre un club » est déjà à 30 par
-- heure (migration 20261203000000) : on aligne.
--
-- Inchangé : 3 demandes par heure et par adresse e-mail (et par compte pour la
-- confirmation), plafond global de 250 e-mails par jour (consume_email_quota).
-- Seul le seuil « origine » change ; le reste de la fonction est identique.
-- CREATE OR REPLACE garde les droits existants (réservée à la clé de service).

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
    and attempted_at >= now() - interval '1 hour';

  -- 30 demandes par heure et par origine ; 3 par heure et par adresse.
  if v_origin >= 30 or v_email >= 3 then
    return false;
  end if;

  insert into private.email_attempts (kind, key_hash)
  values ('origin', p_origin_hash), ('email', p_email_hash);
  return true;
end;
$$;
