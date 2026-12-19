-- Récap de l'année : l'interrupteur de l'admin ouvre ET ferme.
-- Avant : « ouvrir dès maintenant » ne pouvait que forcer l'ouverture ; réglé
-- sur « non », le récap s'ouvrait quand même tout seul après le dernier match
-- de l'année et restait visible 30 jours.
-- Maintenant : activé = ouvert, désactivé = fermé, sans ouverture automatique.
-- L'année montrée est la plus récente qui a au moins un match terminé (année
-- en cours, sinon la précédente : le récap de décembre reste ouvrable en janvier).
-- Les clubs dont le réglage est à 0 passent donc en « fermé » (voulu : l'admin
-- ouvre quand il veut).
begin;

create or replace function private.year_wrapped_open_year()
 returns table(year integer, opens_at timestamptz)
 language sql
 stable security definer
 set search_path to ''
as $function$
  with candidates as (
    select y as year
    from generate_series(
      extract(year from now() at time zone 'Europe/Paris')::integer - 1,
      extract(year from now() at time zone 'Europe/Paris')::integer
    ) as y
    where y >= 2026
  ),
  stats as (
    select
      c.year,
      count(m.id) filter (where m.status in ('termine', 'archive')) as done,
      max(coalesce(m.result_validated_at, m.updated_at))
        filter (where m.status in ('termine', 'archive')) as last_validated
    from candidates c
    left join public.matches m
      on m.kickoff_at >= make_timestamptz(c.year, 1, 1, 0, 0, 0, 'Europe/Paris')
     and m.kickoff_at < make_timestamptz(c.year + 1, 1, 1, 0, 0, 0, 'Europe/Paris')
    group by c.year
  )
  select stats.year, least(stats.last_validated, now())
  from stats
  where stats.done > 0
    and coalesce(private.club_rule('year_wrapped_open_now'), 0) = 1
  order by stats.year desc
  limit 1;
$function$;

do $$
declare
  v_def text := pg_get_functiondef('private.club_rule_catalogue()'::regprocedure);
  v_new text;
begin
  v_new := replace(
    v_def,
    '''Récap de l’année : ouvrir dès maintenant''',
    '''Récap de l’année : ouvert'''
  );
  v_new := replace(
    v_new,
    'Rend le récap de l’année en cours visible tout de suite, même s’il reste des matchs à jouer. Il se met à jour après chaque compte rendu de match. Désactivé : il s’ouvre après le dernier match de l’année.',
    'Activé : le récap de l’année est visible par tous les joueurs. Désactivé : il est fermé. Il ne s’ouvre jamais tout seul.'
  );
  if v_new = v_def
     or position('Il ne s’ouvre jamais tout seul' in v_new) = 0
     or position('Récap de l’année : ouvert''' in v_new) = 0 then
    raise exception 'club_rule_catalogue : ligne year_wrapped_open_now introuvable';
  end if;
  execute v_new;
end;
$$;

commit;
