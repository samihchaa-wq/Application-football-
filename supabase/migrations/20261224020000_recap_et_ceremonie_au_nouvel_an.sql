-- Le récap de l'année et la cérémonie passent le Nouvel An.
--
-- Avant :
--   * dès le premier match terminé de janvier, le récap de décembre était
--     remplacé par celui de la nouvelle année (un seul match), et tout le club
--     recevait « Revis ton année 2027 » ;
--   * la cérémonie suivait : vote coupé, résultats jamais dévoilés, badge du
--     vainqueur perdu. Récap fermé, elle disparaissait même le 1er janvier à
--     minuit.
--
-- Maintenant, chacun garde l'année où l'administrateur l'a ouvert. Ouvert en
-- janvier ou en février, il parle encore de l'année qui vient de finir. Rien ne
-- change d'année tout seul.

-- Année racontée par un récap ouvert à cette date : une année où le club a joué,
-- matchs saisis compris, hors matchs entre nous. Une année qui avait déjà un
-- match à l'ouverture passe avant une année commencée depuis. Rien si aucune.
create function private.recap_year(p_opened_at timestamptz)
returns integer
language sql stable security definer set search_path to '' as $function$
  with opened as (
    select (p_opened_at at time zone 'Europe/Paris')::date as day
  ),
  played as (
    select (match.kickoff_at at time zone 'Europe/Paris')::date as day
    from public.matches match
    where match.status in ('termine', 'archive')
      and match.match_type <> 'entre_nous'
    union all
    select history.match_date
    from public.historical_match_scores history
    where coalesce(history.match_type, '') <> 'entre_nous'
  ),
  years as (
    select extract(year from played.day)::integer as year,
           min(played.day) as first_day
    from played
    group by 1
  )
  select years.year
  from years
  cross join opened
  where years.year between
    greatest(extract(year from opened.day)::integer - 1, 2026)
    and extract(year from opened.day)::integer
  order by
    years.first_day <= opened.day desc,
    case when extract(month from opened.day) <= 2 then years.year else -years.year end
  limit 1;
$function$;
alter function private.recap_year(timestamptz) owner to club_scope;
revoke all on function private.recap_year(timestamptz) from public, anon, authenticated;

create or replace function private.year_wrapped_open_year()
returns table(year integer, opens_at timestamptz)
language sql stable security definer set search_path to '' as $function$
  select private.recap_year(rule.updated_at), rule.updated_at
  from private.club_rules rule
  where rule.club_id = (select private.current_club_id())
    and rule.key = 'year_wrapped_open_now'
    and rule.value = 1
    and private.recap_year(rule.updated_at) is not null;
$function$;

-- Année que l'administrateur prépare. Un vote en cours se termine d'abord.
create or replace function private.year_ceremony_target_year()
returns integer
language sql stable security definer set search_path to '' as $function$
  select coalesce(
    (select max(ceremony.year)
     from public.year_ceremony ceremony
     cross join lateral private.year_ceremony_phase(ceremony.year) phase
     where phase.phase = 'voting'),
    private.recap_year(now()),
    extract(year from now() at time zone 'Europe/Paris')::integer
  );
$function$;

-- Année montrée à tous : la dernière qui a des nominés, sans remonter avant
-- l'activation de la cérémonie.
create or replace function private.year_ceremony_year()
returns integer
language sql stable security definer set search_path to '' as $function$
  select max(nominee.year)
  from private.club_rules rule
  join public.year_ceremony_nominees nominee
    on nominee.year >= greatest(2026, coalesce(
      private.recap_year(rule.updated_at),
      extract(year from rule.updated_at at time zone 'Europe/Paris')::integer
    ))
  join public.year_ceremony_categories category
    on category.key = nominee.category
  where rule.club_id = (select private.current_club_id())
    and rule.key = 'year_ceremony_enabled'
    and rule.value = 1;
$function$;

-- L'administrateur voit pour quelle année il prépare la cérémonie.
create or replace function public.admin_get_year_ceremony_setup()
returns jsonb
language plpgsql stable security definer set search_path to '' as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_target_year();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'key', s.key, 'label', s.label, 'hint', s.hint,
      'kind', s.kind, 'auto', s.auto_nominees, 'year', v_year
    ) order by s.sort_order, s.key)
    from private.year_ceremony_setup() s
  ), '[]'::jsonb);
end;
$function$;

-- Retirer un nominé efface les voix qu'il a reçues. Vote terminé, cela changeait
-- des résultats déjà annoncés à tout le club, sans prévenir.
create or replace function public.admin_set_year_ceremony_nominees(p_category text, p_profile_ids uuid[])
returns integer
language plpgsql security definer set search_path to '' as $function$
declare
  v_year integer;
begin
  if not (select private.is_admin()) or not public.is_active_profile() then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;
  v_year := private.year_ceremony_target_year();
  if exists (
    select 1 from private.year_ceremony_phase(v_year) phase
    where phase.phase = 'closed'
  ) then
    raise exception 'Le vote % est terminé : ses nominés ne changent plus.', v_year
      using errcode = '22023';
  end if;
  -- Les chiffres de l'année peuvent ne pas encore exister (récap pas ouvert).
  if not exists (select 1 from public.year_wrapped w where w.year = v_year) then
    perform private.build_year_wrapped(v_year);
  end if;
  delete from public.year_ceremony_nominees n
  where n.year = v_year and n.category = p_category;
  insert into public.year_ceremony_nominees (year, category, profile_id)
  select v_year, p_category, cand.profile_id
  from private.year_ceremony_candidates(v_year, p_category) cand
  where cand.profile_id = any (coalesce(p_profile_ids, '{}'::uuid[]));
  -- Un joueur sorti de la liste perd les voix déjà reçues dans la catégorie.
  delete from public.year_ceremony_votes v
  where v.year = v_year and v.category = p_category
    and not exists (
      select 1 from private.year_ceremony_nominees(v_year, p_category) nom
      where nom.profile_id = v.candidate_profile_id
    );
  return coalesce(array_length(p_profile_ids, 1), 0);
end;
$function$;

-- Le badge du Ballon d'or porte l'année de la victoire : l'application lisait
-- l'année en cours. Même règle que les badges gagnés, visibles dans le club.
grant select on public.year_ceremony_badge_awards to authenticated;
create policy club_members_read on public.year_ceremony_badge_awards
  for select to authenticated using (true);

do $$
declare
  v_def text := pg_get_functiondef('private.club_rule_catalogue()'::regprocedure);
  v_new text;
begin
  v_new := replace(v_def,
    'Il ne s’ouvre jamais tout seul.',
    'Il ne s’ouvre jamais tout seul et garde l’année où tu l’ouvres (en janvier ou février, l’année d’avant) : pour l’année suivante, ferme-le puis rouvre-le.');
  if v_new = v_def then
    raise exception 'club_rule_catalogue : ligne year_wrapped_open_now introuvable';
  end if;
  v_def := v_new;
  v_new := replace(v_def,
    'Active la cérémonie : chaque joueur vote pour les nominés des catégories que tu crées. Désactivé par défaut.',
    'Prépare tes catégories et tes nominés avec la cérémonie désactivée : dès que tu l’actives, le vote s’ouvre et tout le monde est prévenu.');
  if v_new = v_def then
    raise exception 'club_rule_catalogue : ligne year_ceremony_enabled introuvable';
  end if;
  execute v_new;
end;
$$;
