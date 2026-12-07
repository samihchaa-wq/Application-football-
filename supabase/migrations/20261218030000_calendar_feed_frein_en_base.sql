-- Frein anti-balayage de calendar-feed, tenu en base.
--
-- Avant : un compteur en mémoire par instance de la fonction Edge. Les
-- requêtes se répartissent sur plusieurs instances, donc le plafond n'était
-- jamais atteint (vérifié en direct le 07/12/2026 : 105 liens inconnus
-- à la suite, aucune réponse 429).
-- Maintenant : chaque lien inconnu est compté en base, par adresse réseau
-- hachée. Au-delà de 30 essais ratés par minute, la fonction répond 429.
-- Les liens valides ne comptent pas.

create table if not exists private.calendar_feed_misses (
  origin_hash text not null,
  attempted_at timestamptz not null default now()
);
alter table private.calendar_feed_misses enable row level security;
revoke all on private.calendar_feed_misses from public, anon, authenticated;
-- La fonction ci-dessous tourne avec le rôle club_scope (sans contournement
-- des règles d'accès) : elle seule reçoit un droit et une règle sur la table.
grant select, insert, delete on private.calendar_feed_misses to club_scope;
drop policy if exists calendar_feed_misses_club_scope on private.calendar_feed_misses;
create policy calendar_feed_misses_club_scope on private.calendar_feed_misses
  for all to club_scope using (true) with check (true);

create index if not exists calendar_feed_misses_origin_idx
  on private.calendar_feed_misses (origin_hash, attempted_at);

create function public.consume_calendar_miss_limit(p_origin_hash text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_recent integer;
begin
  if p_origin_hash is null or p_origin_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid origin hash' using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('calendar-miss:' || p_origin_hash, 0)
  );

  delete from private.calendar_feed_misses
  where attempted_at < now() - interval '10 minutes';

  select count(*)::integer
  into v_recent
  from private.calendar_feed_misses
  where origin_hash = p_origin_hash
    and attempted_at >= now() - interval '1 minute';

  if v_recent >= 30 then
    return false;
  end if;

  insert into private.calendar_feed_misses(origin_hash) values (p_origin_hash);
  return true;
end;
$$;

alter function public.consume_calendar_miss_limit(text) owner to club_scope;
revoke all on function public.consume_calendar_miss_limit(text) from public, anon, authenticated;
grant execute on function public.consume_calendar_miss_limit(text) to service_role;

comment on function public.consume_calendar_miss_limit(text) is
  'Frein de calendar-feed : 30 liens inconnus par minute et par adresse réseau hachée. Réservé aux fonctions Edge (service_role).';
