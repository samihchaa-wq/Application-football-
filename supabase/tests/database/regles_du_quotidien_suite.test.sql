begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Suite de regles_du_quotidien : autres règles abîmées exprès sans qu'aucun
-- test ne sonne. Suppression d'un match, factures, vote du Ballon d'or,
-- fichiers d'un club, notifications lues, homonymes, anciens joueurs.

create temporary table suite as
select (public.create_club('Club de la Suite', 'STE')).id as id,
  (public.create_club('Club d''en face', 'FCE')).id as voisin;
grant select on suite to authenticated;
select set_config('app.club_id', (select id::text from suite), true);

insert into auth.users(id, email, raw_user_meta_data, raw_app_meta_data)
select v.id::uuid, v.mail, jsonb_build_object('first_name', v.prenom, 'last_name', v.nom),
  jsonb_build_object('club_id', case when v.nom = 'Voisin' then voisin else club.id end)
from suite club, (values
  ('7e310000-0000-0000-0000-000000000001', 'ste-ada@example.invalid', 'Ada', 'Admin'),
  ('7e310000-0000-0000-0000-000000000002', 'ste-cleo@example.invalid', 'Cléo', 'Coach'),
  ('7e310000-0000-0000-0000-000000000003', 'ste-paul@example.invalid', 'Paul', 'Buteur'),
  ('7e310000-0000-0000-0000-000000000004', 'ste-sam@example.invalid', 'Sam', 'Parti'),
  ('7e310000-0000-0000-0000-000000000005', 'ste-lea@example.invalid', 'Léa', 'Partie'),
  ('7e310000-0000-0000-0000-000000000009', 'ste-max@example.invalid', 'Max', 'Voisin')
) v(id, mail, prenom, nom);
update public.profiles set
  status = case when last_name in ('Parti', 'Partie') then 'archived' else 'active' end,
  role = case when last_name in ('Admin', 'Voisin') then 'admin' else 'pronostiqueur' end
where id::text like '7e310000-%';
select set_config('app.club_id', (select id::text from suite), true);
create function pg_temp.moi(p_no integer) returns void language sql as $function$
  select set_config('request.jwt.claims', format(
    '{"sub":"7e310000-0000-0000-0000-00000000000%s","role":"authenticated"}', p_no), true);
$function$;

-- Une saison va de juillet à juin.
select is(array[private.history_season_name('2026-06-30'),
    private.history_season_name('2026-07-01')], array['2025-2026', '2026-2027'],
  'le 1er juillet ouvre une nouvelle saison');

-- Fichiers : chacun dans son club, dans la limite de place du club.
select pg_temp.moi(3);
select ok(private.storage_object_in_current_club('profile-photos',
  '7e310000-0000-0000-0000-000000000001'), 'un fichier du club est accessible');
select ok(not private.storage_object_in_current_club('profile-photos',
  '7e310000-0000-0000-0000-000000000009'), 'un fichier du club voisin ne l''est pas');
select ok(not private.storage_object_in_current_club('badge-images', null),
  'un fichier sans propriétaire non plus');
select ok(private.club_storage_within_quota('profile-photos'), 'il reste de la place');
update public.clubs set storage_quota_bytes = 0 where id = (select id from suite);
select ok(not private.club_storage_within_quota('profile-photos'),
  'club plein : plus de nouveau fichier');

-- Identité du club et identifiant d'un compte.
select throws_ok('select public.admin_update_club_identity(''Club de la Suite'', ''STE'')',
  '42501', null, 'un joueur ne renomme pas le club');
select throws_ok(
  $$select public.staff_profile_username('7e310000-0000-0000-0000-000000000001')$$,
  '42501', null, 'un joueur ne lit pas l''identifiant d''un autre');
select pg_temp.moi(1);
select is(public.admin_update_club_identity('Club de la Suite', 'DOUZE LETTRE') ->> 'short_name',
  'DOUZE LETTRE', 'un nom court de 12 caractères passe');
select throws_ok(
  'select public.admin_update_club_identity(''Club de la Suite'', ''TREIZE LETTRE'')',
  '22023', null, 'pas 13');
select is(public.staff_profile_username('7e310000-0000-0000-0000-000000000003'),
  (select username from public.profiles where id = '7e310000-0000-0000-0000-000000000003'),
  'l''administrateur lit l''identifiant d''un joueur');
select throws_ok('select public.staff_profile_username(gen_random_uuid())',
  'PT404', null, 'un compte inconnu est signalé');

-- Indisponibilité qui finit aujourd'hui : encore en cours.
insert into public.player_unavailabilities(profile_id, starts_on, ends_on)
select '7e310000-0000-0000-0000-000000000003', jour - 3, jour
from (values ((now() at time zone 'Europe/Paris')::date),
  ((now() at time zone 'Europe/Paris')::date - 10)) v(jour);
select pg_temp.moi(3);
select is(jsonb_path_query_array(public.get_my_unavailabilities(), '$[*].is_past')::text,
  '[false, true]', 'elle n''est passée que le lendemain');

-- Noms du club retrouvés dans les archives ; un homonyme reste sans réponse.
insert into public.seasons(id, name, status) values
  ('7e320000-0000-0000-0000-000000000001', '2096-2097', 'open');
insert into public.season_players(id, season_id, first_name, last_name, is_goalkeeper,
  is_active, is_coach, profile_id)
values
  ('7e370000-0000-0000-0000-000000000002', '7e320000-0000-0000-0000-000000000001',
    'Cléo', 'Coach', false, true, true, '7e310000-0000-0000-0000-000000000002'),
  ('7e370000-0000-0000-0000-000000000003', '7e320000-0000-0000-0000-000000000001',
    'Paul', 'Buteur', false, true, false, '7e310000-0000-0000-0000-000000000003')
on conflict do nothing;
select is(public.resolve_player_identities(array['paul  BUTEUR', 'Inconnu']) -> 'paul buteur',
  (select to_jsonb(player_id) from public.season_players
   where id = '7e370000-0000-0000-0000-000000000003'), 'un nom connu donne le bon joueur');
insert into public.players(display_name) values ('Paul Buteur');
select ok(not public.resolve_player_identities(array['Paul Buteur']) ? 'paul buteur',
  'deux joueurs du même nom : on ne devine pas');

-- Comptes archivés supprimés : chacun devient un « Ancien joueur » distinct, le
-- chiffre du second n'arrête pas tout, et personne d'autre n'est renommé.
select throws_ok(
  $$update public.profiles set last_name = 'Joueur 2'
    where id = '7e310000-0000-0000-0000-000000000003'$$,
  '23514', null, 'personne ne saisit un chiffre dans son nom');
create temporary table ancien as select id, player_id from public.profiles
where id::text like '7e310000-%';
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
select private.prepare_profile_for_hard_deletion('7e310000-0000-0000-0000-000000000004');
select is((select last_name from public.profiles
  where id = '7e310000-0000-0000-0000-000000000005'), 'Partie', 'l''autre compte garde son nom');
select private.prepare_profile_for_hard_deletion('7e310000-0000-0000-0000-000000000005');
select results_eq(
  $$select player.display_name, profile.first_name || ' ' || profile.last_name
    from ancien join public.players player on player.id = ancien.player_id
    join public.profiles profile on profile.id = ancien.id
    where ancien.id::text ~ '[345]$' order by ancien.id$$,
  $$values ('Paul Buteur'::text, 'Paul Buteur'::text), ('Ancien joueur', 'Ancien joueur'),
      ('Ancien joueur 2', 'Ancien joueur 2')$$,
  'deux comptes archivés supprimés : deux anciens joueurs, sans leur vrai nom');
select is((select count(*)::integer from private.payment_alerts
  where kind = 'anonymization_failed'), 0, 'rien à finir à la main');
select set_config('as_grinta.allow_postmatch_composition_write', 'off', true);
select pg_temp.moi(1);

-- Retirer un badge à un joueur le laisse aux autres.
insert into public.badges(code, name, description, emoji, family, kind, category)
values ('suite_essai', 'Badge de la suite', '', '⭐', 'joueur', 'custom', 'special');
insert into public.profile_badges(profile_id, badge_id, source)
select profile.id, badge.id, 'manual' from public.badges badge, public.profiles profile
where badge.code = 'suite_essai' and profile.id in (
  '7e310000-0000-0000-0000-000000000002', '7e310000-0000-0000-0000-000000000003');
select public.staff_revoke_badge('7e310000-0000-0000-0000-000000000003', 'suite_essai');
select is((select string_agg(owned.profile_id::text, ',') from public.profile_badges owned
  join public.badges badge on badge.id = owned.badge_id where badge.code = 'suite_essai'),
  '7e310000-0000-0000-0000-000000000002', 'seul le joueur visé perd le badge');

-- Deux matchs préparés ; en supprimer un laisse l'autre entier.
insert into public.opponents(id, name) values
  ('7e330000-0000-0000-0000-000000000001', 'Rivale de la suite');
insert into public.matches(id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by)
select ('7e340000-0000-0000-0000-00000000000' || no)::uuid,
  '7e320000-0000-0000-0000-000000000001', '7e330000-0000-0000-0000-000000000001',
  (now() at time zone 'Europe/Paris')::date + 1 + no, '20:00', 'domicile', 90, 'a_venir', 'amical',
  '7e310000-0000-0000-0000-000000000001'
from generate_series(1, 2) no;
select private.configure_match_sport_workflow_v2(id, 30, 'now', null)
from public.matches where id::text like '7e340000-%';
insert into public.match_compositions(match_id)
select id from public.matches where id::text like '7e340000-%'
on conflict do nothing;
insert into public.match_predictions(match_id, profile_id, predicted_score_as_grinta, is_filled)
select id, '7e310000-0000-0000-0000-000000000003', 2, true
from public.matches where id::text like '7e340000-%'
on conflict (match_id, profile_id) do update set predicted_score_as_grinta = 2, is_filled = true;

-- Feuille du Live : qui sort de l'effectif quitte celle du match préparé, pas
-- celles des autres matchs.
insert into public.match_composition_entries(match_id, participant_id, zone)
select match_id, id, 'bench' from public.match_sport_participants
where season_player_id = '7e370000-0000-0000-0000-000000000003'
on conflict (match_id, participant_id) do update set zone = 'bench';
update public.match_sport_participants set is_eligible = false
where season_player_id = '7e370000-0000-0000-0000-000000000003';
select private.align_match_live_lineup_participants('7e340000-0000-0000-0000-000000000001');
select is((select array_agg(entry.match_id) from public.match_composition_entries entry
  join public.match_sport_participants participant on participant.id = entry.participant_id
  where participant.season_player_id = '7e370000-0000-0000-0000-000000000003'),
  array['7e340000-0000-0000-0000-000000000002']::uuid[],
  'sorti de l''effectif : il quitte la feuille de ce match seulement');

-- Convocations publiées : seul qui attend une place pour ce match est prévenu.
create temporary table prevenus (match_id uuid, profile_id uuid);
grant insert on prevenus to public;
create or replace function private.dispatch_waitlist_demotion_push(p_match_id uuid, p_profile_id uuid)
returns boolean language plpgsql security definer set search_path to '' as $function$
begin
  insert into pg_temp.prevenus values (p_match_id, p_profile_id);
  return true;
end;
$function$;
update public.match_sport_workflows set convocation_state = 'draft';
update public.match_sport_participants set is_eligible = true, availability_status = 'available',
  convocation_status = case when match_id = '7e340000-0000-0000-0000-000000000002'
    then 'not_convoked' else 'convoked' end::public.sport_convocation_status
where season_player_id = '7e370000-0000-0000-0000-000000000003';
update public.match_sport_workflows set convocation_state = 'published';
select results_eq('select * from prevenus',
  $$values ('7e340000-0000-0000-0000-000000000002'::uuid, '7e310000-0000-0000-0000-000000000003'::uuid)$$,
  'qui passe en liste d''attente est prévenu, pour ce match');

-- Notifications lues : les miennes, de ce genre, de ce match.
insert into private.notification_history(profile_id, kind, match_id, title)
values
  ('7e310000-0000-0000-0000-000000000003', 'essai', '7e340000-0000-0000-0000-000000000001', 'a'),
  ('7e310000-0000-0000-0000-000000000003', 'essai', '7e340000-0000-0000-0000-000000000002', 'b'),
  ('7e310000-0000-0000-0000-000000000003', 'autre', null, 'c'),
  ('7e310000-0000-0000-0000-000000000002', 'essai', '7e340000-0000-0000-0000-000000000001', 'd');
create function pg_temp.lues() returns text language sql as $function$
  select string_agg(title, '' order by title) from private.notification_history
  where read_at is not null and title in ('a', 'b', 'c', 'd');
$function$;
select pg_temp.moi(3);
select public.mark_my_notifications_read_for(array['essai'], '7e340000-0000-0000-0000-000000000001');
select is(pg_temp.lues(), 'a', 'ouvrir un match lit sa notification, pas les autres');
select public.mark_my_notifications_read_for(array['essai']);
select is(pg_temp.lues(), 'ab', 'sans match, toutes celles de ce genre');

-- Alertes de but : à moi seul, tant que je les veux.
select pg_temp.moi(3);
select public.set_match_live_notifications('7e340000-0000-0000-0000-000000000002', true);
select is((select array_agg(profile_id) from public.match_live_notification_subscriptions),
  array['7e310000-0000-0000-0000-000000000003']::uuid[], 'activées pour moi seul');
select pg_temp.moi(2);
select public.set_match_live_notifications('7e340000-0000-0000-0000-000000000002', false);
select is((select count(*)::integer from public.match_live_notification_subscriptions), 1,
  'les couper pour soi ne les coupe pas aux autres');
select throws_ok($$select public.delete_match('7e340000-0000-0000-0000-000000000001')$$,
  '42501', null, 'un coach ne supprime pas un match');

create function pg_temp.reste(p_match uuid) returns integer[] language sql as $function$
  select array[
    (select count(*) from public.match_compositions where match_id = p_match),
    (select count(*) from public.match_sport_workflows where match_id = p_match),
    (select count(*) from public.match_sport_participants where match_id = p_match),
    (select count(*) from public.match_predictions where match_id = p_match and is_filled),
    (select count(*) from public.match_odds where match_id = p_match),
    (select count(*) from public.matches where id = p_match)]::integer[];
$function$;
create temporary table avant as
select pg_temp.reste('7e340000-0000-0000-0000-000000000002') as compte;
select ok(0 <> all (compte), 'le second match a composition, joueurs, pronostic et cotes')
from avant;
select pg_temp.moi(1);
select public.delete_match('7e340000-0000-0000-0000-000000000001');
select is(pg_temp.reste('7e340000-0000-0000-0000-000000000001'), array[0, 0, 0, 0, 0, 0],
  'le match supprimé ne laisse rien');
select is(pg_temp.reste('7e340000-0000-0000-0000-000000000002'), (select compte from avant),
  'l''autre match garde tout');

-- Match reporté, même d'une heure d'hiver à une heure d'été.
update public.matches set meeting_at = (match_date + time '18:30') at time zone 'Europe/Paris'
where id = '7e340000-0000-0000-0000-000000000002';
update public.matches set match_date = match_date + 182
where id = '7e340000-0000-0000-0000-000000000002';
select results_eq(
  $$select meeting_at at time zone 'Europe/Paris' from public.matches
    where id = '7e340000-0000-0000-0000-000000000002'$$,
  $$select (now() at time zone 'Europe/Paris')::date + 185 + time '18:30'$$,
  'le rendez-vous suit le match, à la même heure');

-- Match reporté : ouvert à la main, il reste ouvert ; ouverture automatique,
-- elle suit la nouvelle date.
insert into public.matches(id, season_id, opponent_id, match_date, match_time, location,
  planned_duration_minutes, status, match_type, created_by)
values ('7e340000-0000-0000-0000-000000000003', '7e320000-0000-0000-0000-000000000001',
  '7e330000-0000-0000-0000-000000000001', (now() at time zone 'Europe/Paris')::date + 1, '20:00',
  'domicile', 90, 'a_venir', 'amical', '7e310000-0000-0000-0000-000000000001');
select private.configure_match_sport_workflow_v2('7e340000-0000-0000-0000-000000000003', 30,
  'automatic', null);
select is((select availability_state::text from public.match_sport_workflows
  where match_id = '7e340000-0000-0000-0000-000000000003'), 'open', 'la veille, les présences sont ouvertes');
update public.matches set match_date = match_date + 60
where id = '7e340000-0000-0000-0000-000000000003';
select results_eq(
  $$select workflow.availability_schedule_mode, workflow.availability_state::text,
      workflow.availability_opens_at = private.match_features_open_at(match.kickoff_at)
    from public.match_sport_workflows workflow join public.matches match on match.id = workflow.match_id
    where match.id::text like '7e340000-%' order by match.id$$,
  $$values ('now'::text, 'open'::text, false), ('automatic', 'pending', true)$$,
  'un report ne referme que les présences ouvertes automatiquement');

-- Dernières rencontres : les cinq plus récentes avant ce match.
insert into public.historical_match_scores(id, opponent_id, match_date, score_as_grinta,
  score_adverse, match_type)
select ('7e350000-0000-0000-0000-00000000000' || no)::uuid,
  '7e330000-0000-0000-0000-000000000001', date '2020-01-01' + no, no, 0, 'amical'
from generate_series(1, 6) no;
select is((select array_agg(grinta_score) from public.get_last_opponent_encounters(
  '7e340000-0000-0000-0000-000000000002')), array[6, 5, 4, 3, 2],
  'de la plus récente à la plus ancienne, cinq au plus');

-- Factures : saisir son adresse émet les siennes, pas celles du voisin.
update private.invoice_settings
set seller_name = 'Vendeur de test', seller_address = '1 rue du Test, 31000 Toulouse',
  siret = '12345678900012', contact_email = 'contact@example.invalid';
insert into public.club_payments(club_id, amount_cents, method, received_on, period_end)
select club.id, 7900, 'virement', date '2026-12-20', timestamptz '2028-01-15 12:00+01'
from suite, lateral (values (suite.id), (suite.voisin)) club(id);
select is((select array_agg(distinct status) from public.club_invoices
  where club_id in (select id from suite union all select voisin from suite)),
  array['pending'], 'sans adresse, les factures attendent');
select public.admin_set_club_contact('Ada Admin', null, null, '12 rue du Stade, 31650 Auzielle',
  null, null);
select results_eq(
  $$select invoice.club_id = suite.id, invoice.status, invoice.period_start, invoice.period_end
    from public.club_invoices invoice, suite
    where invoice.club_id in (suite.id, suite.voisin) order by 1 desc$$,
  $$values (true, 'issued'::text, date '2027-01-15', date '2028-01-15'),
      (false, 'pending', date '2027-01-15', date '2028-01-15')$$,
  'la sienne part, pour un an jusqu''à l''échéance ; celle du voisin attend');

-- Vote du Ballon d'or.
delete from public.year_ceremony_categories;
insert into public.year_ceremony_categories(key, label) values ('or', 'Ballon d''or'), ('gant', 'Gant');
insert into private.club_rules(key, value, updated_at)
values ('year_ceremony_enabled', 1, '2096-12-19 20:00+01')
on conflict (club_id, key) do update set value = 1, updated_at = excluded.updated_at;
insert into public.year_ceremony_nominees(year, category, profile_id) values
  (2096, 'or', '7e310000-0000-0000-0000-000000000003'),
  (2096, 'or', '7e310000-0000-0000-0000-000000000001'),
  (2096, 'gant', '7e310000-0000-0000-0000-000000000003');
insert into public.year_ceremony(year, opened_at) values (2096, now());
create function pg_temp.vote(p_categorie text, p_no integer) returns void
language sql as $function$
  select public.cast_year_ceremony_vote(p_categorie,
    ('7e310000-0000-0000-0000-00000000000' || p_no)::uuid);
$function$;
select throws_ok('select pg_temp.vote(''or'', 3)', '42501', null,
  'qui n''a pas joué dans l''année ne vote pas');
select pg_temp.moi(2);
select throws_ok('select pg_temp.vote(''or'', 2)', '22023', null, 'on ne vote pas pour soi');
select throws_ok('select pg_temp.vote(''gant'', 1)', '22023', null,
  'ni pour un joueur nominé ailleurs');
select pg_temp.vote('or', 1);
select pg_temp.vote('or', 3);
select pg_temp.vote('gant', 3);
select results_eq(
  $$select category, candidate_profile_id::text from public.year_ceremony_votes order by 1$$,
  $$values ('gant'::text, '7e310000-0000-0000-0000-000000000003'),
      ('or', '7e310000-0000-0000-0000-000000000003')$$,
  'une voix par catégorie, que le coach peut changer');
create temporary table etat as select public.get_year_ceremony_state() as j;
select is((select array[j ->> 'phase', j ->> 'can_vote', j ->> 'voters',
    jsonb_path_query_array(j, '$.categories[*].my_vote')::text] from etat),
  array['voting', 'true', '1',
    '["7e310000-0000-0000-0000-000000000003", "7e310000-0000-0000-0000-000000000003"]'],
  'il retrouve ses choix');
select throws_ok('select public.admin_close_year_ceremony()', '42501', null,
  'il ne ferme pas le vote');
select pg_temp.moi(3);
select is(public.get_year_ceremony_state() ->> 'can_vote', 'false',
  'sans match joué, l''appli ne propose pas de voter');
select pg_temp.moi(1);
select is(public.admin_count_year_ceremony_category_votes('gant'), 1,
  'l''administrateur sait combien de voix il perdrait');
select ok(public.admin_close_year_ceremony(), 'l''administrateur ferme le vote');
select pg_temp.moi(2);
select throws_ok('select pg_temp.vote(''or'', 1)', '22023', null, 'vote fermé : trop tard');

-- Homme du match : un vote jamais ouvert se ferme à son heure ; le gagnant est
-- félicité, les autres présents l'apprennent, sauf qui a coupé ces messages.
insert into public.season_players(id, season_id, first_name, last_name, is_goalkeeper,
  is_active, is_coach, profile_id)
values ('7e370000-0000-0000-0000-000000000001', '7e320000-0000-0000-0000-000000000001',
  'Ada', 'Admin', false, true, false, '7e310000-0000-0000-0000-000000000001');
insert into public.match_sport_participants(match_id, season_player_id)
select '7e340000-0000-0000-0000-000000000002', id from public.season_players
where id::text like '7e370000-%' on conflict do nothing;
update public.match_sport_participants set final_presence_status = 'present'
where match_id = '7e340000-0000-0000-0000-000000000002';
update public.profiles set notify_motm_vote = false
where id = '7e310000-0000-0000-0000-000000000002';
insert into public.match_sport_motm_elections(match_id, finalization_version, state, opens_at, closes_at)
values ('7e340000-0000-0000-0000-000000000002', 1, 'draft', now() - interval '2 days',
  now() - interval '1 day');
insert into public.match_sport_motm_votes(match_id, voter_profile_id, candidate_participant_id,
  finalization_version)
select match_id, '7e310000-0000-0000-0000-000000000001', id, 1
from public.match_sport_participants
where match_id = '7e340000-0000-0000-0000-000000000002' and season_player_id = '7e370000-0000-0000-0000-000000000003';
select private.transition_match_motm_election('7e340000-0000-0000-0000-000000000002');
select is((select state::text from public.match_sport_motm_elections
  where match_id = '7e340000-0000-0000-0000-000000000002'), 'closed', 'le vote est fermé');
select is(private.match_motm_result_notification_payloads('7e340000-0000-0000-0000-000000000002'),
  jsonb_build_object(
    'winner_profile_ids', jsonb_build_array('7e310000-0000-0000-0000-000000000003'),
    'winner_title', 'Homme du match',
    'winner_message', 'Bravo, tu es l’Homme du match !',
    'general_profile_ids', jsonb_build_array('7e310000-0000-0000-0000-000000000001'),
    'general_title', 'Homme du match',
    'general_message', 'Paul est l’Homme du match !'),
  'à chacun son message');

select * from finish();
rollback;
