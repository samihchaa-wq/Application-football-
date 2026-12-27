# Trois essais à lancer : le hacker, la foule, le touche à tout

Demandés par Samih le 27 décembre 2026. Une conversation d'IA par essai, **après la fusion de la PR #660 et avant d'allumer le nouveau design chez un vrai club**.

| Rôle | Ce qu'il cherche | Message à coller |
|---|---|---|
| Le hacker | entrer là où il ne doit pas | « Tu es le hacker. Lis docs/essais/hacker.md et fais ce qu'il demande. » |
| La foule | ce qui casse ou ralentit à beaucoup | « Tu es la foule. Lis docs/essais/foule.md et fais ce qu'il demande. » |
| Le touche à tout | les bêtises qu'on ne peut pas rattraper | « Tu es le touche à tout. Lis docs/essais/touche-a-tout.md et fais ce qu'il demande. » |

Les trois peuvent tourner en même temps : chacun a sa copie et sa branche. Les fusions se font l'une après l'autre.

## Règles communes

1. Lire d'abord `CLAUDE.md`, `AGENTS.md` et `docs/HANDOFF.md`.
2. **Jamais sur l'appli en ligne, ni sur la base commerciale**, même en lecture répétée. Tout se passe sur la copie locale décrite plus bas, avec de faux clubs. Ne pas toucher à AS Grinta (l'original) ni à Carte soirée. Aucun coût, aucun secret.
3. Un problème n'existe que s'il est **reproduit**. Pour chacun : la preuve, un essai qui échoue, la correction, l'essai qui passe. Jamais d'essai retiré ou sauté.
4. Une base se corrige avec une **nouvelle** migration ; aucune ancienne n'est modifiée. Suivre `docs/database-release-process.md`.
5. Essayer deux clubs : un avec le nouveau design allumé, un avec l'ancien.
6. Travailler sur sa branche, grouper les envois (les contrôles GitHub sont comptés), **ne rien fusionner sans le mot « fusionne » de Samih**.
7. Une règle du jeu, un texte ou un effacement qui demande un choix : une question courte à Samih, avec une réponse proposée. Ne pas deviner.
8. Rendre compte simplement, en français : ce qui est grave, ce qui est corrigé, ce qui attend Samih, ce qui n'a pas été essayé.

## Vérifier d'abord que la copie est possible

Samih compte lancer ces essais avec ChatGPT (Codex). La copie a besoin de **Docker** (l'outil qui fait tourner une base d'essai sur la machine), de Flutter, de Chromium et d'Internet pour les télécharger. Dans l'espace en ligne de Codex, Internet est coupé par défaut et rien ne garantit que Docker démarre.

**Premier geste de chaque essai** : lancer Docker et la base d'essai. Si ça ne marche pas, s'arrêter et le dire à Samih tout de suite, avec ce qui manque. Ne jamais se rabattre sur la base en ligne, et ne jamais présenter une simple lecture du code comme un essai réussi.

## Monter la copie locale

Chemin suivi le 27 décembre 2026 dans un conteneur de Claude Code (Docker, Flutter et Chromium y sont déjà).

```bash
E=<dossier de travail hors du projet>; P=<dossier du projet>
setsid nohup dockerd > $E/dockerd.log 2>&1 &            # si Docker ne tourne pas
mkdir -p $E/cli && (cd $E/cli && npm init -y && npm install supabase@2)
mkdir -p $E/base && cp -r $P/supabase $E/base/ && cd $E/base
$E/cli/node_modules/.bin/supabase start -x studio,imgproxy,edge-runtime,logflare,vector
U=postgresql://postgres:postgres@127.0.0.1:54322/postgres
psql $U -f $P/supabase/tests/bootstrap/pgtap_like_compat.sql
psql $U -f $P/supabase/tests/bootstrap/grant_pgtap_test_helpers.sql
cd $P && psql $U --single-transaction -v ON_ERROR_STOP=1 -v demo_password='<mot de passe inventé>' \
  -v username_domain='comptes.club-app.local' -f supabase/demo/club_demo.sql
psql $U -c "update public.clubs set nouveau_design = true where name = 'FC Démo'"
```

- « Data limit exceeded » au démarrage : `supabase stop --no-backup`, puis `supabase db start` suffit pour les essais de la base ; relancer `start` plus tard pour l'appli.
- Comptes du club de démonstration : `demoadmin` (coach) et `demojoueur` (joueur).
- L'appli : copier `config/production.json` hors du projet, y mettre l'adresse et la clé locales données par `supabase status`, puis `flutter build web --release --no-web-resources-cdn --dart-define-from-file=<cette copie>`. L'ouvrir avec Playwright. Ne jamais construire avec `config/production.json` pour un essai.
- Les fonctions serveur (inscription, comptes, notifications, paiement) ne démarrent pas avec cette commande : leurs essais se lancent avec Deno, comme dans `.github/workflows/supabase_business_tests.yml`.
