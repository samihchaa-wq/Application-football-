-- Récap de l'année : il s'ouvre tout seul du 20 décembre à 12 h au 31 décembre
-- à 23 h 59 (heure de Paris), pour l'année en cours.
--
-- « Ouvrir dès maintenant » reste là pour l'ouvrir en dehors de ces dates. Un
-- récap ouvert à la main le reste jusqu'à ce que l'administrateur le ferme, ou
-- jusqu'au 20 décembre suivant : celui de la nouvelle année prend alors la place
-- et l'interrupteur revient sur « non ».
--
-- Première ouverture automatique : le 20 décembre 2027. Les récaps 2026 déjà
-- ouverts à la main ne bougent pas.

-- L'heure que lit le récap. À part, pour que les essais choisissent leur jour.
create function private.year_wrapped_now()
returns timestamptz
language sql stable security definer set search_path to '' as $function$
  select now();
$function$;

-- Dernière ouverture automatique passée ; rien avant celle de 2027.
create function private.year_wrapped_last_auto_open()
returns timestamptz
language sql stable security definer set search_path to '' as $function$
  select max(opening.opens_at)
  from generate_series(
    2027,
    extract(year from private.year_wrapped_now() at time zone 'Europe/Paris')::integer
  ) as y
  cross join lateral (
    select make_timestamptz(y, 12, 20, 12, 0, 0, 'Europe/Paris') as opens_at
  ) opening
  where opening.opens_at <= private.year_wrapped_now();
$function$;

create or replace function private.year_wrapped_open_year()
returns table(year integer, opens_at timestamptz)
language sql stable security definer set search_path to '' as $function$
  with clock as (
    select
      private.year_wrapped_last_auto_open() as auto_open,
      extract(year from private.year_wrapped_now() at time zone 'Europe/Paris')::integer
        as this_year
  ),
  choices as (
    -- Du 20 au 31 décembre : l'année en cours, si le club y a joué.
    select clock.this_year as year, clock.auto_open as opens_at, 1 as priority
    from clock
    where extract(year from clock.auto_open at time zone 'Europe/Paris') = clock.this_year
      and private.recap_year(private.year_wrapped_now()) = clock.this_year
    union all
    -- Ouvert à la main depuis la dernière ouverture automatique.
    select private.recap_year(rule.updated_at), rule.updated_at, 2
    from private.club_rules rule
    cross join clock
    where rule.club_id = (select private.current_club_id())
      and rule.key = 'year_wrapped_open_now'
      and rule.value = 1
      and (clock.auto_open is null or rule.updated_at >= clock.auto_open)
  )
  select choices.year, choices.opens_at
  from choices
  where choices.year is not null
  order by choices.priority
  limit 1;
$function$;

create or replace function private.process_year_wrapped()
returns integer
language plpgsql security definer set search_path to '' as $function$
declare
  v_year integer;
  v_done integer := 0;
begin
  -- Une ouverture à la main de l'année d'avant est finie : l'interrupteur
  -- revient sur « non », il ne doit pas annoncer un récap fermé comme ouvert.
  delete from private.club_rules rule
  where rule.club_id = (select private.current_club_id())
    and rule.key = 'year_wrapped_open_now'
    and rule.updated_at < private.year_wrapped_last_auto_open();

  select open_year.year into v_year from private.year_wrapped_open_year() open_year;
  if v_year is null then
    -- Récap fermé : la cérémonie, elle, suit son propre interrupteur.
    perform private.process_year_ceremony(private.year_ceremony_year());
    return 0;
  end if;

  v_done := private.refresh_year_wrapped(v_year);

  perform private.notify_year_wrapped_ready(v_year);
  perform private.process_year_ceremony(private.year_ceremony_year());
  return v_done;
end;
$function$;

alter function private.year_wrapped_now() owner to club_scope;
alter function private.year_wrapped_last_auto_open() owner to club_scope;
revoke all on function private.year_wrapped_now() from public, anon, authenticated;
revoke all on function private.year_wrapped_last_auto_open() from public, anon, authenticated;

do $$
declare
  v_def text := pg_get_functiondef('private.club_rule_catalogue()'::regprocedure);
  v_new text;
begin
  v_new := replace(v_def,
    '''Récap de l’année : ouvert''',
    '''Récap de l’année : ouvrir dès maintenant''');
  if v_new = v_def then
    raise exception 'club_rule_catalogue : nom de year_wrapped_open_now introuvable';
  end if;
  v_def := v_new;
  v_new := replace(v_def,
    'Désactivé : il est fermé. Il ne s’ouvre jamais tout seul et garde l’année où tu l’ouvres (en janvier ou février, l’année d’avant) : pour l’année suivante, ferme-le puis rouvre-le.',
    'Désactivé : il s’ouvre tout seul du 20 décembre à 12 h au 31 décembre à 23 h 59. Ouvert à la main, il garde l’année où tu l’ouvres (en janvier ou février, l’année d’avant) jusqu’à ce que tu le fermes, ou jusqu’au 20 décembre suivant.');
  if v_new = v_def then
    raise exception 'club_rule_catalogue : texte de year_wrapped_open_now introuvable';
  end if;
  execute v_new;
end;
$$;
