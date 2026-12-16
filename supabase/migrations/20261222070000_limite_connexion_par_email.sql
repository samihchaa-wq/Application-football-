-- Connexion par e-mail : limite d'essais (défaut SE1 de l'audit du 16/12).
--
-- « resolve-login » (fonction account-email) répondait sans aucune limite :
-- n'importe qui pouvait tester des adresses et savoir lesquelles ont un compte.
-- On plafonne : 120 recherches par heure et par réseau (un vestiaire entier
-- sur le même Wi-Fi passe très largement), 20 par heure et par adresse.
-- Les clés sont préfixées côté fonction (« login: ») : ce compteur ne touche
-- pas à celui de « mot de passe oublié ». Réservée à la clé de service.
create or replace function public.consume_login_lookup_limit(p_origin_hash text, p_email_hash text)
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
    pg_catalog.hashtextextended(p_origin_hash, 2)
  );

  select count(*)::integer into v_origin
  from private.email_attempts
  where kind = 'origin' and key_hash = p_origin_hash
    and attempted_at >= now() - interval '1 hour';

  select count(*)::integer into v_email
  from private.email_attempts
  where kind = 'email' and key_hash = p_email_hash
    and attempted_at >= now() - interval '1 hour';

  if v_origin >= 120 or v_email >= 20 then
    return false;
  end if;

  insert into private.email_attempts (kind, key_hash)
  values ('origin', p_origin_hash), ('email', p_email_hash);
  return true;
end;
$$;

revoke all on function public.consume_login_lookup_limit(text, text) from public, anon, authenticated;
grant execute on function public.consume_login_lookup_limit(text, text) to service_role;
