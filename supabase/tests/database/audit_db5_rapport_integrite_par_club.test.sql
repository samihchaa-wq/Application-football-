-- Audit DB5 : faux positif. Le rapport est exécuté par le rôle club_scope (sans contournement des
-- règles de club) : il ne voit que le club courant. Ce test verrouille cette garantie.
begin;

grant execute on function public.staff_app_integrity_report() to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into auth.users (id, email, raw_user_meta_data)
values ('97000000-0000-0000-0000-000000000001', 'db5@example.invalid',
        '{"first_name":"Db","last_name":"Cinq"}'::jsonb);
update public.profiles set role = 'admin', status = 'active', updated_at = now()
where id = '97000000-0000-0000-0000-000000000001';

select set_config('request.jwt.claims',
  '{"sub":"97000000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select set_config('test.db5_before', (public.staff_app_integrity_report()->>'total_issues'), true);
reset role;

select set_config('request.jwt.claims', '', true);

-- Autre club avec 2 anomalies : match terminé sans score + saison ouverte en double
insert into public.clubs (id, name, short_name, invite_code, status)
values ('97000000-0000-0000-0000-0000000000c1', 'Club DB5', 'DBF', 'DBFIVEAB', 'active');
insert into public.seasons (id, name, status, club_id) values
  ('97000000-0000-0000-0000-0000000000e1', '2031-2032', 'open', '97000000-0000-0000-0000-0000000000c1');
insert into public.matches (season_id, match_date, match_time, location, planned_duration_minutes, status, club_id)
values ('97000000-0000-0000-0000-0000000000e1', current_date - 3, '20:00', 'domicile', 90, 'termine',
        '97000000-0000-0000-0000-0000000000c1');

select set_config('request.jwt.claims',
  '{"sub":"97000000-0000-0000-0000-000000000001","role":"authenticated","aud":"authenticated"}', true);
set local role authenticated;
select is(
  (public.staff_app_integrity_report()->>'total_issues'),
  current_setting('test.db5_before'),
  'les anomalies d''un autre club ne sont pas comptées'
);
reset role;

select * from finish();
rollback;
