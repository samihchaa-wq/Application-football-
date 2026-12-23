begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Des règles de tous les jours qu'aucun test ne surveillait : abîmées exprès,
-- les 287 autres fichiers restaient verts. Droits du coach, lien d'agenda,
-- photo de profil, adversaires, cérémonie, clean sheets, indisponibilités,
-- alertes d'argent et accès d'un club.

create temporary table quotidien as
select (public.create_club('Club du Quotidien', 'QTD')).id as id,
  (public.create_club('Club d''à côté', 'ACT')).id as voisin;
grant select on quotidien to authenticated;
select set_config('app.club_id', (select id::text from quotidien), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.mail, jsonb_build_object('first_name', v.prenom, 'last_name', v.nom),
  jsonb_build_object('club_id', case when v.nom = 'Voisin' then voisin else club.id end)
from quotidien club, (values
  ('7e210000-0000-0000-0000-000000000001', 'qtd-ada@example.invalid', 'Ada', 'Admin'),
  ('7e210000-0000-0000-0000-000000000002', 'qtd-cleo@example.invalid', 'Cléo', 'Coach'),
  ('7e210000-0000-0000-0000-000000000003', 'qtd-paul@example.invalid', 'Paul', 'Joueur'),
  ('7e210000-0000-0000-0000-000000000004', 'qtd-sam@example.invalid', 'Sam', 'Ancien'),
  ('7e210000-0000-0000-0000-000000000009', 'qtd-max@example.invalid', 'Max', 'Voisin')
) v(id, mail, prenom, nom);
update public.profiles set
  status = case when id = '7e210000-0000-0000-0000-000000000004' then 'archived' else 'active' end,
  role = case when id in ('7e210000-0000-0000-0000-000000000001',
    '7e210000-0000-0000-0000-000000000009') then 'admin' else 'pronostiqueur' end
where id::text like '7e210000-%';
select set_config('app.club_id', (select id::text from quotidien), true);

create function pg_temp.moi(p_no integer) returns void language sql as $function$
  select set_config('request.jwt.claims', format(
    '{"sub":"7e210000-0000-0000-0000-00000000000%s","role":"authenticated"}', p_no), true);
$function$;

insert into public.seasons(id, name, status) values
  ('7e220000-0000-0000-0000-000000000001', '2096-2097', 'open');
insert into public.season_players(id, season_id, first_name, last_name, is_goalkeeper,
  is_active, is_coach, profile_id)
values
  ('7e270000-0000-0000-0000-000000000002', '7e220000-0000-0000-0000-000000000001',
    'Cléo', 'Coach', false, true, true, '7e210000-0000-0000-0000-000000000002'),
  ('7e270000-0000-0000-0000-000000000003', '7e220000-0000-0000-0000-000000000001',
    'Paul', 'Joueur', true, true, false, '7e210000-0000-0000-0000-000000000003')
on conflict do nothing;
insert into public.opponents(id, name) values
  ('7e230000-0000-0000-0000-000000000001', 'Adversaire du calendrier'),
  ('7e230000-0000-0000-0000-000000000002', 'Adversaire des archives'),
  ('7e230000-0000-0000-0000-000000000003', 'Adversaire jamais joué');
insert into public.matches(id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by)
values
  ('7e240000-0000-0000-0000-000000000001', '7e220000-0000-0000-0000-000000000001',
    '7e230000-0000-0000-0000-000000000001', date '2096-09-20', '20:00', 'domicile', 90,
    'a_venir', 'amical', '7e210000-0000-0000-0000-000000000001'),
  ('7e240000-0000-0000-0000-000000000002', '7e220000-0000-0000-0000-000000000001',
    '7e230000-0000-0000-0000-000000000001', date '2096-09-27', '20:00', 'exterieur', 90,
    'a_venir', 'amical', '7e210000-0000-0000-0000-000000000001');

-- Le coach et l'administrateur ont la main sur le match, pas le joueur.
select pg_temp.moi(1);
select ok(private.is_match_coach_or_admin('7e240000-0000-0000-0000-000000000001'),
  'l''administrateur a la main sur le match');
select pg_temp.moi(2);
select ok(private.is_match_coach_or_admin('7e240000-0000-0000-0000-000000000001'),
  'le coach a la main sur le match');
select pg_temp.moi(3);
select ok(not private.is_match_coach_or_admin('7e240000-0000-0000-0000-000000000001'),
  'un joueur n''a pas la main sur le match');
update public.season_players set is_active = false
where profile_id = '7e210000-0000-0000-0000-000000000002';
select pg_temp.moi(2);
select ok(not private.is_match_coach_or_admin('7e240000-0000-0000-0000-000000000001'),
  'un coach retiré de l''effectif n''a plus la main');
update public.season_players set is_active = true
where profile_id = '7e210000-0000-0000-0000-000000000002';

-- Lien d'agenda : un par personne, toujours le même, jamais pour un compte
-- archivé.
select pg_temp.moi(3);
select set_config('test.lien', public.get_or_create_calendar_subscription_token()::text, true);
select is(public.get_or_create_calendar_subscription_token()::text,
  current_setting('test.lien'), 'le lien d''agenda ne change pas d''une fois sur l''autre');
select pg_temp.moi(1);
select isnt(public.get_or_create_calendar_subscription_token()::text,
  current_setting('test.lien'), 'deux personnes ont deux liens différents');
select pg_temp.moi(4);
select throws_ok('select public.get_or_create_calendar_subscription_token()',
  '42501', null, 'un compte archivé n''obtient pas de lien d''agenda');

-- Photo de profil : seulement un fichier de son propre dossier.
select ok(private.profile_photo_path_allowed('7e210000-0000-0000-0000-000000000003',
  '7e210000-0000-0000-0000-000000000003/moi.jpg'), 'sa propre photo est acceptée');
select ok(private.profile_photo_path_allowed('7e210000-0000-0000-0000-000000000003', null),
  'pas de photo : accepté');
select ok(not private.profile_photo_path_allowed('7e210000-0000-0000-0000-000000000003',
  '7e210000-0000-0000-0000-000000000001/elle.jpg'), 'la photo d''un autre est refusée');
select ok(not private.profile_photo_path_allowed('7e210000-0000-0000-0000-000000000003',
  '7e210000-0000-0000-0000-000000000003/../7e210000-0000-0000-0000-000000000001/elle.jpg'),
  'un chemin qui remonte chez un autre est refusé');
select ok(not private.profile_photo_path_allowed('7e210000-0000-0000-0000-000000000003',
  '7e210000-0000-0000-0000-000000000003/'), 'un dossier sans fichier est refusé');

-- Adversaires : seul celui qui n'a servi nulle part se supprime.
insert into public.historical_match_scores(id, opponent_id, match_date, score_as_grinta,
  score_adverse, match_type)
values
  ('7e250000-0000-0000-0000-000000000001', '7e230000-0000-0000-0000-000000000002',
    date '2096-10-05', 3, 0, 'championnat'),
  ('7e250000-0000-0000-0000-000000000002', '7e230000-0000-0000-0000-000000000002',
    date '2096-10-12', 2, 2, 'championnat'),
  ('7e250000-0000-0000-0000-000000000003', '7e230000-0000-0000-0000-000000000002',
    date '2096-10-19', 1, 2, 'championnat');
select pg_temp.moi(3);
select throws_ok(
  $$select public.admin_delete_unused_opponent('7e230000-0000-0000-0000-000000000003')$$,
  '42501', null, 'un joueur ne supprime pas un adversaire');
select pg_temp.moi(1);
select throws_ok(
  $$select public.admin_delete_unused_opponent('7e230000-0000-0000-0000-000000000001')$$,
  '23503', null, 'un adversaire du calendrier reste');
select throws_ok(
  $$select public.admin_delete_unused_opponent('7e230000-0000-0000-0000-000000000002')$$,
  '23503', null, 'un adversaire des anciens matchs reste');
select ok(public.admin_delete_unused_opponent('7e230000-0000-0000-0000-000000000003'),
  'un adversaire jamais joué se supprime');
select is((select count(*)::integer from public.opponents
  where id::text like '7e230000-%'), 2, 'et lui seul');

-- Adresse retenue par défaut : le stade du club à domicile, celui de
-- l'adversaire à l'extérieur.
select public.admin_set_match_address('7e240000-0000-0000-0000-000000000001',
  '1 rue du Club', true);
select public.admin_set_match_address('7e240000-0000-0000-0000-000000000002',
  '2 rue d''en Face', true);
select is((select home_address from public.club_settings
  where club_id = (select id from quotidien)), '1 rue du Club',
  'à domicile, l''adresse devient celle du club');
select is((select address from public.opponents
  where id = '7e230000-0000-0000-0000-000000000001'), '2 rue d''en Face',
  'à l''extérieur, elle devient celle de l''adversaire');

-- Droits et statuts des comptes.
select pg_temp.moi(3);
select throws_ok(
  $$select public.admin_update_profile_fields('7e210000-0000-0000-0000-000000000003', 'admin', null, null)$$,
  '42501', null, 'un joueur ne se nomme pas administrateur');
select throws_ok('select public.update_my_admin_availability_notification(true)',
  '42501', null, 'un joueur ne reçoit pas les alertes des administrateurs');
select pg_temp.moi(1);
select throws_ok(
  $$select public.admin_update_profile_fields('7e210000-0000-0000-0000-000000000001', 'pronostiqueur', null, null)$$,
  '42501', null, 'un administrateur ne change pas son propre rôle');
select ok(public.admin_update_profile_fields(
  '7e210000-0000-0000-0000-000000000003', null, null, false), 'il change le poste d''un joueur');
select results_eq(
  $$select role, status, is_goalkeeper from public.profiles
    where id = '7e210000-0000-0000-0000-000000000003'$$,
  $$values ('pronostiqueur'::text, 'active'::text, false)$$,
  'sans toucher à son rôle ni à son accès');
select public.update_my_admin_availability_notification(true);
select ok((select notify_admin_availability_change from public.profiles
  where id = '7e210000-0000-0000-0000-000000000001'),
  'l''administrateur active ses alertes de disponibilité');

-- Cérémonie : catégories créées, rangées, supprimées ; une catégorie recréée
-- retrouve son badge.
insert into public.badges(code, name, description, emoji, family, kind, category, club_id)
select 'ballondor_quotidien', 'Meilleur Copain', '', '🏆', 'joueur', 'custom', 'palmares', id
from quotidien;
delete from public.year_ceremony_categories;
select pg_temp.moi(3);
select throws_ok(
  $$select public.admin_save_year_ceremony_category(null, 'Pirate', '', 'general', true)$$,
  '42501', null, 'un joueur ne crée pas de catégorie');
select pg_temp.moi(1);
select set_config('test.un',
  public.admin_save_year_ceremony_category(null, 'Premier', '', 'general', true), true);
select set_config('test.deux',
  public.admin_save_year_ceremony_category(null, 'Meilleur copain', '', 'general', true), true);
select set_config('test.trois',
  public.admin_save_year_ceremony_category(null, 'Troisième', '', 'general', true), true);
select is((select badge_code from public.year_ceremony_categories
  where key = current_setting('test.deux')), 'ballondor_quotidien',
  'une catégorie recréée sous le même nom retrouve son badge');
select public.admin_move_year_ceremony_category(current_setting('test.trois'), -1);
select is((select string_agg(label, ' > ' order by sort_order)
  from public.year_ceremony_categories), 'Premier > Troisième > Meilleur copain',
  'monter une catégorie l''échange avec sa voisine');
select public.admin_move_year_ceremony_category(current_setting('test.un'), -1);
select is((select string_agg(label, ' > ' order by sort_order)
  from public.year_ceremony_categories), 'Premier > Troisième > Meilleur copain',
  'la première ne monte pas plus haut');

insert into private.club_rules(key, value, updated_at)
values ('year_ceremony_enabled', 1, '2096-12-19 20:00+01')
on conflict (club_id, key) do update set value = 1, updated_at = excluded.updated_at;
insert into public.year_ceremony_nominees(year, category, profile_id) values
  (2096, current_setting('test.deux'), '7e210000-0000-0000-0000-000000000003'),
  (2096, current_setting('test.un'), '7e210000-0000-0000-0000-000000000002');
select is(array(select profile_id from private.year_ceremony_nominees(2096, current_setting('test.deux'))),
  array['7e210000-0000-0000-0000-000000000003']::uuid[],
  'chaque catégorie a ses propres nominés');
insert into public.year_ceremony(year, opened_at, closed_at)
values (2096, now() - interval '2 days', now());
insert into public.year_ceremony_votes(year, category, voter_profile_id, candidate_profile_id)
values (2096, current_setting('test.deux'), '7e210000-0000-0000-0000-000000000001',
  '7e210000-0000-0000-0000-000000000003');
select is(jsonb_path_query_array(public.get_year_ceremony_results(),
  '$.results[*].podium[*].me')::text, '[false]', 'un autre que le gagnant n''est pas fêté');
select pg_temp.moi(3);
select is(jsonb_path_query_array(public.get_year_ceremony_results(),
  '$.results[*].podium[*].me')::text, '[true]', 'le gagnant est fêté sur son écran');
select ok(public.claim_year_ceremony_badge(current_setting('test.deux')),
  'il reçoit son badge');
select is((select string_agg(badge.code, ',') from public.profile_badges owned
  join public.badges badge on badge.id = owned.badge_id
  where owned.profile_id = '7e210000-0000-0000-0000-000000000003'
    and badge.code like 'ballondor%'), 'ballondor_quotidien',
  'le badge de sa catégorie, pas un autre');
select pg_temp.moi(1);
select public.admin_delete_year_ceremony_category(current_setting('test.un'));
select results_eq(
  $$select category = current_setting('test.deux') from public.year_ceremony_nominees$$,
  $$values (true)$$, 'supprimer une catégorie laisse les nominés des autres');

-- Saison d'archives : le gardien garde ses matchs sans encaisser, un joueur de
-- champ seulement ceux de l'équipe.
insert into public.historical_match_players(match_id, player_id, source_name, is_present,
  is_motm, goals, is_goalkeeper)
select score.id, player.player_id, 'peu importe', true,
  player.is_coach and score.score_adverse = 0, case when player.is_coach then 0 else 1 end,
  not player.is_coach
from public.historical_match_scores score
cross join public.season_players player
where score.id::text like '7e250000-%' and player.season_id = '7e220000-0000-0000-0000-000000000001'
  and player.id::text like '7e270000-%';
update public.season_players set is_coach = false
where id = '7e270000-0000-0000-0000-000000000002';
select results_eq(
  $$select sp.first_name, t.matches_played, t.wins, t.draws, t.losses, t.goals, t.hdm,
      t.clean_sheets, t.team_clean_sheets
    from private.archive_season_totals('7e220000-0000-0000-0000-000000000001') t
    join public.season_players sp on sp.id = t.season_player_id order by 1$$,
  $$values ('Cléo'::text, 3, 1, 1, 1, 0, 1, 0, 1), ('Paul'::text, 3, 1, 1, 1, 3, 0, 1, 1)$$,
  'les totaux des anciens matchs sont justes, clean sheets compris');
update public.season_players set is_coach = true
where id = '7e270000-0000-0000-0000-000000000002';

-- Indisponibilité : un match déplacé dans une période d'absence rend le joueur
-- absent ; déplacé en dehors, on lui redemande.
select pg_temp.moi(1);
select private.configure_match_sport_workflow_v2(
  '7e240000-0000-0000-0000-000000000001', 30, 'automatic', null);
insert into public.player_unavailabilities(profile_id, starts_on, ends_on, reason)
values ('7e210000-0000-0000-0000-000000000003', date '2096-11-01', date '2096-11-10', 'Vacances');
select is((select availability_status::text from public.match_sport_participants
  where match_id = '7e240000-0000-0000-0000-000000000001'
    and season_player_id = '7e270000-0000-0000-0000-000000000003'), 'no_response',
  'avant le report, le joueur n''a pas répondu');
update public.matches set match_date = date '2096-11-03'
where id = '7e240000-0000-0000-0000-000000000001';
select is((select availability_status::text from public.match_sport_participants
  where match_id = '7e240000-0000-0000-0000-000000000001'
    and season_player_id = '7e270000-0000-0000-0000-000000000003'), 'absent',
  'match reporté pendant ses vacances : absent');
update public.matches set match_date = date '2096-11-20'
where id = '7e240000-0000-0000-0000-000000000001';
select is((select availability_status::text from public.match_sport_participants
  where match_id = '7e240000-0000-0000-0000-000000000001'
    and season_player_id = '7e270000-0000-0000-0000-000000000003'), 'no_response',
  'reporté après ses vacances : on lui redemande');

-- Argent : l'alerte dit de quel club et de quel montant il s'agit.
select vault.create_secret('test-token', 'push_internal_token')
where not exists (select 1 from vault.secrets secret where secret.name = 'push_internal_token');
update private.invoice_settings set contact_email = 'editeur@example.invalid', alert_emails = '{}';
select set_config('test.marque',
  (select coalesce(max(id), 0) from net.http_request_queue)::text, true);
insert into private.payment_alerts(kind, stripe_object_id, club_name, amount_cents, message)
values ('payment_failed', 'pi_quotidien', 'Club du Quotidien', 7900, 'Carte refusée.');
select is(
  (select convert_from(queue.body, 'UTF8')::jsonb ->> 'text' from net.http_request_queue queue
   where queue.id > current_setting('test.marque')::bigint
     and queue.url like '%/functions/v1/account-email'),
  E'Carte refusée.\nClub : Club du Quotidien\nMontant : 79.00 €',
  'l''e-mail d''alerte nomme le club et le montant');

-- Console : suspendre un club n'en touche pas un autre.
insert into private.platform_operators(user_id) values ('7e210000-0000-0000-0000-000000000009');
update public.club_subscriptions set access_reopened_at = '2096-01-01 12:00+00'
where club_id in (select id from quotidien union all select voisin from quotidien);
select pg_temp.moi(9);
select public.platform_set_club_access((select id from quotidien), true);
select results_eq(
  $$select club.status, sub.access_reopened_at is null
    from public.clubs club join public.club_subscriptions sub on sub.club_id = club.id
    where club.id in (select id from quotidien union all select voisin from quotidien)
    order by club.name desc$$,
  $$values ('suspended'::text, true), ('active'::text, false)$$,
  'suspendre un club laisse l''autre ouvert');
select throws_ok(
  $$select public.platform_prepare_card_refund(gen_random_uuid(), 100)$$,
  'PT404', null, 'rembourser un paiement inconnu est refusé');
select is(jsonb_path_query_array(public.platform_club_billing((select id from quotidien)),
  '$.admins[*].name')::text, '["Ada Admin"]',
  'la fiche d''un club ne liste que ses administrateurs');

select * from finish();
rollback;
