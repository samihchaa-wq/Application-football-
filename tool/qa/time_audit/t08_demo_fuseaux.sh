#!/usr/bin/env bash
# T08 : le script de remise à zéro du club de démo (nuit, 03:17 UTC) rejoué avec 4 fuseaux de session
# différents, puis 2 fois de suite. Il se vérifie lui-même (exactement 1 match à venir, etc.).
# Limite : l'horloge réelle ne peut pas être décalée (les gardes de la base lisent now()) :
# les dates simulées (29 février, changement d'heure...) ne sont donc pas rejouables ici.
set -u
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
export PGPASSWORD=${PGPASSWORD:-postgres}
for tz in UTC Pacific/Auckland America/Los_Angeles Europe/Paris Europe/Paris; do
  out=$(PGTZ=$tz psql -h ${PGHOST:-127.0.0.1} -p ${PGPORT:-54322} -U postgres -X -q -v ON_ERROR_STOP=1 --single-transaction \
        -v demo_password='DemoPassw0rd12!' -v username_domain='example.test' -f "$ROOT/supabase/demo/club_demo.sql" 2>&1 | tail -4 | tr '\n' ' ')
  if echo "$out" | grep -qi "prêt"; then echo "OK   [P3] T08 démo rejouée, fuseau de session $tz"; else echo "FAIL [P2] T08 démo rejouée, fuseau $tz => ${out:0:200}"; fi
done
