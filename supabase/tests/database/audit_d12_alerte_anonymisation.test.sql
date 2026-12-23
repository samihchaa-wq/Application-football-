begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- D12 : un échec d'anonymisation crée une alerte « À faire » pour l'éditeur.
-- La suppression d'un compte agit avec les droits du club : c'est avec eux que
-- l'alerte doit pouvoir s'écrire (cas complet dans supprimer_compte_apres_match).
set local role club_scope;
select lives_ok(
  $$select private.report_anonymization_failure('d1200000-0000-0000-0000-000000000001', '22023')$$,
  'D12 : la suppression de compte peut écrire l''alerte'
);
reset role;
select is(
  (select kind from private.payment_alerts
   where stripe_object_id = 'anonymize:d1200000-0000-0000-0000-000000000001'),
  'anonymization_failed',
  'D12 : l''alerte anonymization_failed est enregistrée'
);

select * from finish();
rollback;
