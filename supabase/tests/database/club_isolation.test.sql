begin;


-- Ces essais partent de l'ancien design, où ces réglages comptent encore.
alter table public.clubs alter column nouveau_design set default false;
update public.clubs set nouveau_design = false where nouveau_design;
-- Fonctions retirées aux comptes connectés par la migration 20261217000000 :
-- ce test s'en sert comme outil de préparation, il leur redonne le droit dans
-- sa propre transaction (annulée à la fin).
do $grant$ declare r record; begin
  for r in select p.oid::regprocedure as sig from pg_proc p
    where (p.pronamespace::regnamespace::text, p.proname) in (('public','platform_list_clubs'), ('public','platform_update_club'), ('public','platform_record_offline_payment'), ('private','is_platform_operator'), ('private','jwt'), ('private','role'))
  loop execute format('grant execute on function %s to authenticated', r.sig); end loop;
end $grant$;

-- Ancienne(s) RPC retirée(s) aux comptes connectés par la migration
-- 20261125000000 (l'appli ne les appelle plus). Ce test exerce encore leur
-- logique interne : le droit est rendu le temps du test, annulé au rollback.
grant execute on function public.admin_recent_client_incidents(integer) to authenticated;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Deux clubs dans la même base : aucun ne doit voir, modifier ou recevoir les
-- données de l'autre, ni par les tables, ni par les vues, ni par les fonctions
-- serveur. La transaction est annulée à la fin.
create temporary table test_clubs (label text primary key, id uuid not null) on commit drop;
grant select on test_clubs to authenticated;

insert into test_clubs
select 'a', (public.create_club('Club Alpha Tests', 'ALPHA', '#112233', '#FFFFFF', 'Europe/Paris', null)).id;
insert into test_clubs
select 'b', (public.create_club('Club Bravo Tests', 'BRAVO', '#332211', '#000000', 'Europe/Paris', null)).id;

insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select
  '1c000000-0000-0000-0000-00000000000a', 'admin-alpha@example.invalid',
  jsonb_build_object('first_name', 'Admin', 'last_name', 'Alpha'),
  jsonb_build_object('club_id', id)
from test_clubs where label = 'a';
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select
  '1c000000-0000-0000-0000-00000000000b', 'admin-bravo@example.invalid',
  jsonb_build_object('first_name', 'Admin', 'last_name', 'Bravo'),
  jsonb_build_object('club_id', id)
from test_clubs where label = 'b';

select is(
  (select club_id from public.profiles where id = '1c000000-0000-0000-0000-00000000000a'),
  (select id from test_clubs where label = 'a'),
  'un nouveau compte est rattaché au club indiqué à l’inscription'
);

update public.profiles
set role = 'admin', status = 'active'
where id in (
  '1c000000-0000-0000-0000-00000000000a',
  '1c000000-0000-0000-0000-00000000000b'
);

select is(
  (select count(*) from public.badges where club_id = (select id from test_clubs where label = 'a')),
  (select count(*) from private.badge_templates),
  'chaque club reçoit son propre jeu de badges à la création'
);

-- ---------------------------------------------------------------------------
-- Club Alpha
-- ---------------------------------------------------------------------------
select set_config(
  'request.jwt.claims',
  '{"sub":"1c000000-0000-0000-0000-00000000000a","role":"authenticated","aud":"authenticated"}',
  true
);
set local role authenticated;

select is(
  (select private.current_club_id()),
  (select id from test_clubs where label = 'a'),
  'le club courant est celui du compte connecté'
);

select lives_ok(
  $$select public.get_or_create_opponent('Adversaire Alpha')$$,
  'Alpha crée un adversaire par la fonction serveur'
);
insert into public.seasons (id, name, status)
values ('2c000000-0000-0000-0000-00000000000a', '2098-2099', 'open');

select is(
  (select array_agg(distinct club_id) from (
     select club_id from public.opponents
     union all
     select club_id from public.seasons
   ) created),
  array[(select id from test_clubs where label = 'a')],
  'les lignes créées sans préciser le club sont rangées dans le club du compte'
);

select is((select count(*) from public.clubs), 1::bigint, 'Alpha ne voit qu’un club');
select is(
  (select name from public.clubs), 'Club Alpha Tests', 'Alpha voit son propre club'
);
select is(
  (select count(*) from public.staff_list_profiles()), 1::bigint,
  'les fonctions serveur ne renvoient à Alpha que ses membres'
);
select is(
  (select count(*) from public.badges),
  (select count(*) from public.badges where club_id = (select id from test_clubs where label = 'a')),
  'Alpha ne voit que ses badges'
);

select lives_ok(
  $$select public.log_client_incident('incident-alpha', 'test', 'test', '0')$$,
  'un membre d’Alpha signale un incident de l’application'
);
select is(
  (select count(*) from public.admin_recent_client_incidents()
   where reference = 'incident-alpha'),
  1::bigint,
  'l’administrateur d’Alpha voit les incidents de son club'
);

reset role;

-- ---------------------------------------------------------------------------
-- Club Bravo
-- ---------------------------------------------------------------------------
select set_config(
  'request.jwt.claims',
  '{"sub":"1c000000-0000-0000-0000-00000000000b","role":"authenticated","aud":"authenticated"}',
  true
);
set local role authenticated;

select is(
  (select count(*) from public.opponents), 0::bigint,
  'Bravo ne voit pas les adversaires d’Alpha'
);
select is(
  (select count(*) from public.seasons), 0::bigint,
  'Bravo ne voit pas les saisons d’Alpha'
);
select is(
  (select count(*) from public.staff_list_profiles()
   where id = '1c000000-0000-0000-0000-00000000000a'),
  0::bigint,
  'les fonctions serveur ne révèlent pas à Bravo les membres d’Alpha'
);
select is(
  (select count(*) from public.v_classement_general
   where profile_id = '1c000000-0000-0000-0000-00000000000a'),
  0::bigint,
  'les classements de Bravo ne contiennent pas les membres d’Alpha'
);
select is(
  (select count(*) from public.admin_recent_client_incidents()
   where reference = 'incident-alpha'),
  0::bigint,
  'l’administrateur de Bravo ne voit pas les incidents d’Alpha'
);

select throws_ok(
  $$insert into storage.objects (id, bucket_id, name, owner, owner_id, metadata)
    values (
      '3c000000-0000-0000-0000-00000000000b',
      'profile-photos',
      '1c000000-0000-0000-0000-00000000000a/intrus.png',
      '1c000000-0000-0000-0000-00000000000b',
      '1c000000-0000-0000-0000-00000000000b',
      '{"mimetype":"image/png","size":10}'::jsonb
    )$$,
  '42501',
  null,
  'l’administrateur de Bravo ne peut pas déposer dans le dossier photo d’un membre d’Alpha'
);
select throws_ok(
  $$insert into storage.objects (id, bucket_id, name, owner, owner_id, metadata)
    select
      '3c000000-0000-0000-0000-00000000000c',
      'badge-images',
      'club-logos/' || id || '/logo.png',
      '1c000000-0000-0000-0000-00000000000b',
      '1c000000-0000-0000-0000-00000000000b',
      '{"mimetype":"image/png","size":10}'::jsonb
    from test_clubs where label = 'a'$$,
  '42501',
  null,
  'l’administrateur de Bravo ne peut pas déposer dans le dossier logo d’Alpha'
);
select lives_ok(
  $$insert into storage.objects (id, bucket_id, name, owner, owner_id, metadata)
    values (
      '3c000000-0000-0000-0000-00000000000d',
      'profile-photos',
      '1c000000-0000-0000-0000-00000000000b/avatar.png',
      '1c000000-0000-0000-0000-00000000000b',
      '1c000000-0000-0000-0000-00000000000b',
      '{"mimetype":"image/png","size":10}'::jsonb
    )$$,
  'l’administrateur de Bravo dépose dans son propre dossier photo'
);

with touched as (
  update public.opponents set name = 'Piraté'
  where name = 'Adversaire Alpha'
  returning 1
)
select is((select count(*) from touched), 0::bigint, 'Bravo ne peut pas modifier une ligne d’Alpha');

with removed as (
  delete from public.opponents
  where name = 'Adversaire Alpha'
  returning 1
)
select is((select count(*) from removed), 0::bigint, 'Bravo ne peut pas supprimer une ligne d’Alpha');

select throws_ok(
  $$insert into public.seasons (name, status, club_id)
    select '2097-2098', 'terminee', id from test_clubs where label = 'a'$$,
  '42501',
  null,
  'Bravo ne peut pas écrire dans le club Alpha'
);

select throws_ok(
  $$update public.profiles
    set club_id = (select id from test_clubs where label = 'a')
    where id = '1c000000-0000-0000-0000-00000000000b'$$,
  null,
  null,
  'un membre ne peut pas se déplacer lui-même dans un autre club'
);

-- Les règles d'unicité valent par club : même nom de saison, même adversaire.
select lives_ok(
  $$insert into public.seasons (id, name, status)
    values ('2c000000-0000-0000-0000-00000000000b', '2098-2099', 'open')$$,
  'deux clubs peuvent avoir une saison ouverte du même nom'
);
select lives_ok(
  $$select public.get_or_create_opponent('Adversaire Alpha')$$,
  'deux clubs peuvent avoir un adversaire du même nom'
);

reset role;

select is(
  (select count(*) from public.opponents
   where name = 'Adversaire Alpha'
     and club_id in (select id from test_clubs)),
  2::bigint,
  'chaque club garde sa propre ligne, intacte'
);

-- Journal des incidents : la purge quotidienne passe dans chaque club, sans
-- compte connecté, comme la tâche planifiée.
insert into private.client_incident_log (reference, operation, error_type, app_version, created_at, club_id)
select 'ancien-' || label, 'test', 'test', '0', now() - interval '120 days', id from test_clubs;
insert into private.client_incident_log (reference, operation, error_type, app_version, created_at, club_id)
select 'recent-' || label, 'test', 'test', '0', now(), id from test_clubs;
select set_config('request.jwt.claims', '', true);
select is(
  private.purge_client_incident_log_all_clubs(now()),
  2,
  'la purge supprime les incidents anciens des deux clubs'
);
select is(
  (select count(*) from private.client_incident_log where reference like 'recent-%'),
  2::bigint,
  'la purge garde les incidents récents des deux clubs'
);

-- Fichiers : chaque sens, chaque sorte de dossier, et les chemins mal formés.
insert into public.season_players (id, season_id, first_name, last_name, club_id)
values ('5c000000-0000-0000-0000-00000000000a', '2c000000-0000-0000-0000-00000000000a', 'Joueur', 'Alpha',
        (select id from test_clubs where label = 'a'));

create temporary table storage_cases (
  actor text, bucket text, path text, allowed boolean
) on commit drop;
grant select on storage_cases to authenticated;
insert into storage_cases
select 'b', 'profile-photos', '1c000000-0000-0000-0000-00000000000a/x.png', false union all
select 'b', 'profile-photos', 'season/5c000000-0000-0000-0000-00000000000a/x.png', false union all
select 'b', 'profile-photos', 'guest/x.png', false union all
select 'b', 'profile-photos', 'x.png', false union all
select 'b', 'profile-photos', 'pas-un-uuid/x.png', false union all
select 'a', 'profile-photos', 'season/5c000000-0000-0000-0000-00000000000a/x.png', true union all
select 'a', 'profile-photos', '1c000000-0000-0000-0000-00000000000b/x.png', false union all
select 'a', 'badge-images', 'club-logos/' || (select id from test_clubs where label = 'b') || '/x.png', false union all
select 'a', 'badge-images', 'club-logos/' || (select id from test_clubs where label = 'a') || '/x.png', true;

-- Renvoie 'ok' si le dépôt passe, sinon le code d'erreur exact. Un refus
-- n'est compté comme bon que s'il vient de la règle de cloisonnement (42501).
create function pg_temp.storage_try(p_actor text, p_bucket text, p_path text) returns text
language plpgsql as $$
declare
  v_user uuid := ('1c000000-0000-0000-0000-00000000000' || p_actor)::uuid;
  v_state text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  execute 'set local role authenticated';
  begin
    insert into storage.objects (bucket_id, name, owner, owner_id, metadata)
    values (p_bucket, p_path, v_user, v_user, '{"mimetype":"image/png","size":10}'::jsonb);
    execute 'reset role';
    return 'ok';
  exception when others then
    get stacked diagnostics v_state = returned_sqlstate;
    execute 'reset role';
    return v_state;
  end;
end;
$$;

select is(
  (select coalesce(string_agg(format('%s %s/%s => %s', actor, bucket, path, outcome), ', '), '')
   from (
     select actor, bucket, path, allowed, pg_temp.storage_try(actor, bucket, path) as outcome
     from storage_cases
   ) tried
   where outcome is distinct from case when allowed then 'ok' else '42501' end),
  '',
  'chaque dépôt de fichier n’est accepté que dans un dossier de son propre club, et chaque refus vient de la règle de cloisonnement'
);

-- Aucune table métier n'échappe au cloisonnement.
select is(
  (
    select coalesce(string_agg(n.nspname || '.' || c.relname, ', ' order by 1), '')
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where c.relkind in ('r', 'p')
      and n.nspname in ('public', 'private')
      and (n.nspname || '.' || c.relname) not in (
        'public.clubs',
        'private.badge_templates',
        'private.local_default_club',
        'private.registration_attempts',
        'private.calendar_feed_misses',
        'private.prediction_reminder_cron_config',
        'private.sport_waitlist_engine_activation',
        -- Singleton global non lie a un club : identique a l activation moteur.
        'private.waitlist_auto_activation',
        'private.platform_operators',
        'private.email_confirmations',
        'private.email_attempts',
        -- Coordonnées de l'éditeur et compteur de numéros de facture :
        -- globaux, sans droit pour aucun compte.
        'private.invoice_settings',
        'private.invoice_counters',
        -- Gestionnaire : réglages de l'offre, compteur d'avoirs, événements
        -- et alertes Stripe ; globaux, sans droit pour aucun compte connecté.
        'private.billing_settings',
        'private.credit_note_counters',
        'private.stripe_events',
        'private.payment_alerts',
        'private.pending_refunds',
        -- File d'attente des recalculs de badges : aucun droit pour un compte connecté.
        'private.badge_recalc_pending',
        -- Journal des actions de la console éditeur : global, sans droit pour un compte.
        'private.platform_audit_log',
        -- Copie publique de l'offre commerciale (audit L08) : lecture seule, sans club.
        'public.public_offer_terms',
        -- Compteur d'e-mails du jour : global, sans droit pour un compte.
        'private.email_daily_usage',
        -- Preuve d'acceptation des CGU (RG1) : empreinte sans club, globale, sans droit pour un compte.
        'private.terms_acceptance_proof',
        -- Hôtes de stockage autorisés pour les adresses d'images : global, sans droit pour un compte.
        'private.allowed_storage_hosts'
      )
      and not exists (
        select 1 from pg_policy p
        where p.polrelid = c.oid
          and p.polname = 'club_isolation'
          and not p.polpermissive
      )
  ),
  '',
  'toute table métier porte la règle de cloisonnement par club'
);

-- Aucune fonction privilégiée ne contourne les règles d'accès, hors la courte
-- liste de relais techniques relus.
select is(
  (
    select coalesce(string_agg(p.oid::regprocedure::text, ', ' order by 1), '')
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    join pg_roles r on r.oid = p.proowner
    where n.nspname in ('public', 'private')
      and p.prosecdef
      and (r.rolbypassrls or r.rolsuper or r.rolname = 'postgres')
      and p.oid::regprocedure::text not in (
        'private.current_club_id()',
        'private.uid()',
        'private.role()',
        'private.jwt()',
        'private.http_post(text,jsonb,jsonb,jsonb,integer)',
        'private.edge_function_url(text)',
        'private.vault_secrets()',
        'private.provision_club(uuid)',
        'private.run_for_each_club(text)',
        -- Alertes e-mail à l'éditeur (PAY-06) : texte fixe, aucun accès aux données d'un club.
        'private.notify_publisher(text,text)',
        'private.email_payment_alert()',
        'private.email_failed_stripe_event()',
        'private.run_for_each_club_with_due_live_events(text)',
        -- Un téléphone change de compte : efface la ligne de l'ancien club, et rien d'autre.
        'private.release_push_endpoint(text)',
        'create_club(text,text,text,text,text,uuid)',
        'club_for_invite_code(text)',
        'promote_club_founder(uuid,uuid)',
        'found_club(uuid,uuid,text)',
        'discard_empty_club(uuid)',
        'discard_unfinished_profile(uuid,uuid)',
        'invite_code_failure_reason(text)',
        'username_for_confirmed_email(text)',
        'consume_email_rate_limit(text,text)',
        'request_contact_email(uuid,text,text)',
        'confirm_contact_email(text)',
        'profile_for_recovery_email(text)',
        'profile_for_login_email(text)',
        'handle_new_auth_user()',
        -- Console de l'éditeur, réservée aux comptes de private.platform_operators.
        'platform_list_clubs()',
        'platform_update_club(uuid,text,text,timestamp with time zone,timestamp with time zone,integer,integer,bigint,text)',
        'platform_health()',
        'platform_record_offline_payment(uuid,integer,text,date,text)',
        -- Paiement par carte (Stripe) : effet commun d'un paiement, interne ;
        -- administrateur du club (même suspendu pour impayé) ; confirmation
        -- de Stripe réservée à service_role.
        'private.apply_club_payment(uuid,integer,text,date,text,uuid,text)',
        'private.billing_admin_club_id()',
        'admin_prepare_card_payment()',
        'stripe_record_card_payment(uuid,text,integer,text)',
        -- Gestionnaire de l'éditeur (garde is_platform_operator) et suivi
        -- Stripe (service_role seulement).
        'private.apply_refund(uuid,integer,text,text,text,uuid)',
        'platform_record_manual_payment(uuid,integer,text,date,text,text)',
        'platform_grant_free_period(uuid,integer,integer,text)',
        'platform_record_refund(uuid,integer,text,text,text)',
        'platform_prepare_card_refund(uuid,integer)',
        'platform_payment_alerts()',
        'platform_resolve_alert(uuid)',
        'platform_billing_settings()',
        'platform_save_billing_settings(integer,integer)',
        'platform_set_club_terms(uuid,integer,text)',
        'platform_set_club_access(uuid,boolean)',
        'platform_note_pending_refund(uuid,text,integer)',
        'platform_ledger(date,date)',
        'platform_list_credit_notes()',
        'stripe_log_event(text,text,boolean,boolean,text)',
        'stripe_attach_card_details(text,text,integer,text)',
        'stripe_record_refund(text,text,integer,text)',
        'stripe_record_dispute(text,text,integer,text,text)',
        'stripe_record_payment_problem(text,uuid,text)',
        'platform_club_billing(uuid)',
        'platform_control_overview()',
        -- Contrat du club et export de ses données (audit L06/L09) : administrateur
        -- seulement, tout est filtré par le club courant ; l'export lit des tables
        -- fermées au rôle de cloisonnement.
        'admin_get_club_contract()',
        'admin_accept_club_contract(text)',
        'admin_export_club_data()',
        -- Changement de mot de passe : lit auth.users (fermé au rôle de cloisonnement)
        -- et ne modifie que le profil du demandeur.
        'complete_password_change()',
        -- Effacement planifié des clubs impayés depuis 3 ans (tâche de nuit).
        'private.purge_expired_clubs(timestamp with time zone)',
        -- Comptes inactifs depuis 3 ans (tâche de nuit) : réservées à la
        -- fonction serveur account-email (service_role).
        'internal_inactive_accounts(timestamp with time zone)',
        'internal_record_inactive_notice(uuid,timestamp with time zone,boolean,timestamp with time zone)',
        'platform_invoice_settings()',
        'platform_save_invoice_settings(text,text,text,text)',
        'platform_set_club_billing_details(uuid,text,text)',
        'platform_list_invoices()',
        'platform_issue_pending_invoices()',
        'platform_discard_pending_invoice(uuid)',
        -- Triggers internes des factures : créent ou écartent la facture du
        -- paiement qui vient d'être noté ou supprimé par l'éditeur.
        -- Garde du dernier administrateur : trigger interne, ne lit que le club de la ligne modifiée.
        'private.guard_last_club_admin()',
        'private.create_invoice_for_payment()',
        'private.discard_pending_invoice_of_payment()',
        -- Émet la facture en attente du club dont l'adresse vient d'être renseignée.
        'private.issue_invoices_when_address_known()',
        'private.is_platform_operator()',
        -- Trigger interne sans argument : émet uniquement une révision pour
        -- la ligne déjà autorisée, y compris lors d'une opération éditeur.
        'private.signal_club_configuration_change()',
        -- État du club lisible même quand il est suspendu.
        'get_my_club_access()',
        -- Aide posée par l'amorce des tests, absente d'une vraie base.
        -- Privileged trigger-only snapshot capture: EXECUTE revoked from clients;
        -- the snapshot table has restrictive tenant RLS and read-only grants.
        'private.capture_match_kit_snapshot(uuid)',
        'private.trigger_match_kit_snapshot()',
        'private.ci_direct_player_identity_default()',
        -- Recalcul des badges (D10) : appelé par le trigger et la tâche planifiée,
        -- sans droit pour un compte connecté ; le club est passé en argument.
        'private.recalculate_club_badges(uuid)',
        'private.process_badge_recalc()',
        -- Garde de suppression d'un joueur (D06) : trigger interne.
        'private.guard_season_player_delete()',
        -- Un seul match par jour dans l'historique (D5) : trigger interne qui
        -- ne compare que les lignes du club de la ligne insérée.
        'private.refuse_second_historical_match_same_day()',
        'private.sync_public_offer_terms()',
        -- Quota d'e-mails (X05) : réservé au serveur (service_role), global.
        'consume_email_quota(integer)',
        -- Limite d'essais de la connexion par e-mail (SE1) : compteurs globaux par
        -- réseau et par adresse, service_role seulement.
        'consume_login_lookup_limit(text,text)',
        -- Connexion par e-mail : rend l'identifiant seulement si le mot de passe
        -- est le bon, service_role seulement.
        'resolve_login_with_password(text,text)',
        -- Changement d'adresse e-mail : compare le mot de passe d'UN compte,
        -- service_role seulement.
        'account_password_matches(uuid,text)',
        -- Alerte de tâche planifiée en échec (TA3) : écrit dans la table globale des alertes
        -- éditeur, sans droit pour un compte connecté.
        'private.report_scheduled_task_failure(text,uuid,text,text)',
        -- Alerte d'anonymisation en échec (D12) : même table globale des alertes
        -- éditeur, sans droit pour un compte connecté.
        'private.report_anonymization_failure(uuid,text)',
        -- Purge nocturne des journaux de notifications (NE12) : tâche planifiée, tous clubs.
        'private.purge_notification_journals(timestamp with time zone)',
        -- Effacement de clubs (RG5/RG10) : sans droit pour un compte connecté ;
        -- le club est passé en argument (service_role ou éditeur seulement).
        'private.erase_clubs(uuid[])',
        'erase_empty_club(uuid)',
        'private.erase_club_on_request(uuid)',
        -- Preuve d'acceptation des CGU (RG1) : table sans club, déclencheurs et purge internes.
        'private.record_terms_proof()',
        'private.mark_terms_proof_account_deleted()',
        'private.purge_terms_proofs(timestamp with time zone)',
        -- Annulation d'un match (LG1) : lit seulement si le Live d'UN match a
        -- démarré ; appelé par cancel_match et le garde du match (déjà
        -- cloisonnés), sans droit pour un compte connecté.
        'private.match_live_started(uuid)',
        -- Contrôle d'adresse d'image : lit la liste fixe des hôtes autorisés
        -- (aucune donnée de club), sans droit pour un compte connecté.
        'private.is_app_storage_url(text,text)'
      )
  ),
  '',
  'aucune fonction serveur ne contourne le cloisonnement'
);

select * from finish();
rollback;
