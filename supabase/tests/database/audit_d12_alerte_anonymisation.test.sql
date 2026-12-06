begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- D12 : un échec d'anonymisation doit pouvoir créer une alerte « À faire ».
-- On vérifie que le type d'alerte existe et que la fonction de suppression
-- sait l'écrire (le texte de la fonction contient l'insertion).
select lives_ok(
  $$insert into private.payment_alerts (kind, stripe_object_id, message)
    values ('anonymization_failed', 'anonymize:test', 'test')$$,
  'D12 : le type d''alerte anonymization_failed est accepté'
);

select ok(
  position('anonymization_failed' in pg_get_functiondef(
    'private.prepare_profile_for_hard_deletion(uuid)'::regprocedure)) > 0,
  'D12 : la suppression de compte crée une alerte si l''anonymisation échoue'
);

select * from finish();
rollback;
