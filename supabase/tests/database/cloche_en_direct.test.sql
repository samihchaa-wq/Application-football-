-- Une notification rangée envoie le petit signal qui met la cloche à jour chez
-- les membres dont l'application est ouverte.
begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users (id, email, raw_user_meta_data)
values ('c8100000-0000-0000-0000-000000000001', 'cloche-alice@example.invalid',
        '{"first_name":"Alice","last_name":"Cloche"}'::jsonb);
update public.profiles set status = 'active'
where id = 'c8100000-0000-0000-0000-000000000001';

create temporary table avant on commit drop as
select revision, sports_revision, profile_revision
from public.shared_data_change_signals
where key = 'global' and club_id = private.current_club_id();

select public.internal_record_notification_history(
  'custom', null, array['c8100000-0000-0000-0000-000000000001'::uuid],
  'Rendez-vous avancé', 'On se retrouve à 14 h.', null, null
);

select results_eq(
  $$select s.revision - a.revision, s.sports_revision - a.sports_revision,
           s.profile_revision - a.profile_revision
    from public.shared_data_change_signals s, avant a
    where s.key = 'global' and s.club_id = private.current_club_id()$$,
  $$values (1::bigint, 1::bigint, 0::bigint)$$,
  'une notification rangée envoie un seul signal, en version légère'
);

update private.notification_history set read_at = now()
where profile_id = 'c8100000-0000-0000-0000-000000000001';
select results_eq(
  $$select s.revision - a.revision
    from public.shared_data_change_signals s, avant a
    where s.key = 'global' and s.club_id = private.current_club_id()$$,
  $$values (1::bigint)$$,
  'la lire ne prévient pas tout le club'
);

select * from finish();
rollback;
