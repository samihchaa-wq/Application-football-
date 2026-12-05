# Scénarios Playwright en local (audit du 05/12/2026)

Base Supabase **locale uniquement** (ports 54321/54322). Ne jamais pointer vers la production.

1. `supabase start`, puis `psql ... -f supabase/demo/club_demo.sql` (mot de passe `AuditLocal#2026x`, domaine `comptes.club-app.local`), puis `mkusers.sql`.
2. Construire l'appli avec `--dart-define` vers `http://127.0.0.1:54321`, remplacer `a-remplacer.supabase.co` par `127.0.0.1:54321` dans `build/web/index.html` (règle CSP), servir sur le port 8080.
3. `node sa_login.mjs` (sauvegarde les sessions), puis `node sc_*.mjs`.
Les chemins `/opt/node-tools` et l'identifiant du match (`h.mjs`) sont propres à l'environnement d'audit. Les scénarios `sc_live*`, `sc_motm`, `sc_cascade` modifient la base locale (à rejouer sur base neuve).
