# Audit temps et automatismes (05/12/2026)

Rejoue sur une base Supabase **locale** (jamais la production) : changements d'heure, minuit, 29 février, passage d'année, fuseaux, saisons, abonnement, tâches planifiées (deux fois de suite, en échec).

1. `supabase start -x vector,logflare,imgproxy,studio,mailpit,edge-runtime`
2. Club démo : `psql -h 127.0.0.1 -p 54322 -U postgres --single-transaction -v demo_password=... -v username_domain=example.test -f supabase/demo/club_demo.sql`
3. `tool/qa/time_audit/run_all.sh` (refuse toute base non locale ; chaque test est annulé en fin de transaction).

Les « FAIL » sont des défauts constatés (TA1 à TA8, voir LISTE_A_CORRIGER.md), pas des erreurs du harnais. Aucun code de l'appli n'est modifié.
