-- Les quatre badges « jours sur l'appli » s'appellent « Jongle niveau 1 » à
-- « Jongle niveau 4 » : le niveau que prend l'avatar (get_match_avatars).

-- 1. Pour les prochains clubs : dernière définition (20261225120000), seuls le
--    nom et la phrase changent.
create or replace function private.trg_app_day_badges_on_design() returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_previous_club text := coalesce(current_setting('app.club_id', true), '');
  v_profile_id uuid;
begin
  perform set_config('app.club_id', new.id::text, true);

  if new.nouveau_design then
    insert into public.badges (
      club_id, code, name, description, emoji, family, auto, metric, threshold,
      sort_order, kind, category, color, has_star
    )
    select
      new.id, 'app_days__' || badge.days, 'Jongle niveau ' || badge.niveau,
      format(
        'Se connecter %s jours sur l’appli. Ton avatar passe au niveau %s de jongles.',
        badge.days, badge.niveau
      ),
      '🤹', 'joueur', true, 'app_days', badge.days,
      badge.sort_order, 'tier', 'joueur_all_time', badge.color, badge.days = 100
    from (values
      (10, 90, 1, '#4FA9E8'),
      (20, 91, 2, '#1E3A8A'),
      (50, 92, 3, '#7C3AED'),
      (100, 93, 4, '#1C1C24')
    ) as badge(days, sort_order, niveau, color)
    on conflict (club_id, code) do nothing;

    for v_profile_id in
      select distinct visit.profile_id
      from private.profile_daily_visits visit
      where visit.club_id = new.id
    loop
      perform private.award_app_day_badges(v_profile_id);
    end loop;
    -- Sans notification : tout le club la recevrait le même jour.
    delete from private.badge_unlock_push_queue queue
    using public.badges badge
    where badge.id = queue.badge_id
      and badge.club_id = new.id
      and badge.metric = 'app_days';
  else
    delete from public.badges where club_id = new.id and metric = 'app_days';
  end if;

  perform set_config('app.club_id', v_previous_club, true);
  return null;
end;
$$;

-- 2. Pour les clubs qui les ont déjà. Les badges gagnés ne bougent pas.
update public.badges badge
set name = 'Jongle niveau ' || palier.niveau,
    description = format(
      'Se connecter %s jours sur l’appli. Ton avatar passe au niveau %s de jongles.',
      badge.threshold, palier.niveau
    )
from (values (10, 1), (20, 2), (50, 3), (100, 4)) as palier(jours, niveau)
where badge.metric = 'app_days'
  and badge.threshold = palier.jours;
