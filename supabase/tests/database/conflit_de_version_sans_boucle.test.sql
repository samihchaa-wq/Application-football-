begin;

set local search_path = public, extensions, pg_catalog;
select plan(2);

-- L'API (PostgREST) rejoue sans fin une transaction qui échoue avec 40001 ou
-- 40P01, même après le départ de l'appli : la personne n'a jamais de réponse
-- et la base tourne dans le vide. Un refus écrit par nos fonctions doit donc
-- porter un autre code : PT409 (conflit) ou PT503 (réessaie plus tard).
select is(
  (select coalesce(string_agg(p.oid::regprocedure::text, ', '), '')
   from pg_proc p
   join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private')
     and p.prosrc ~* 'errcode\s*=\s*''?(40001|40P01|serialization_failure|deadlock_detected)'),
  '',
  'aucune fonction ne refuse une demande avec un code que l''API rejoue sans fin'
);

-- Toute réponse d'un joueur prend les verrous dans le même ordre (match,
-- saison, suivi du match), sinon deux joueurs qui répondent au même moment se
-- bloquent l'un l'autre (voir tests/concurrency/test_availability_concurrency.py).
select is(
  (select coalesce(string_agg(p.proname, ', ' order by p.proname), '')
   from pg_proc p
   join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'private'
     and p.proname in (
       'set_my_match_availability', 'override_match_availability',
       'set_match_convocation', 'configure_match_sport_workflow_v2',
       'finalize_match_waitlist_turns_internal', 'sync_player_unavailability'
     )
     and p.prosrc !~ 'private\.lock_match_squads'),
  '',
  'toutes les écritures de présence verrouillent le match dans le même ordre'
);

select * from finish();
rollback;
