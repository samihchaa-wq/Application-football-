#!/usr/bin/env bash
# Rejoue tout l'audit « temps et automatismes » sur une base Supabase LOCALE (jamais la production).
# Prérequis : supabase start (127.0.0.1:54322) + club démo chargé (supabase/demo/club_demo.sql).
# Chaque fichier .sql tourne dans une transaction annulée : la base n'est pas modifiée.
set -u
cd "$(dirname "$0")"
export PGPASSWORD=${PGPASSWORD:-postgres}
case "${PGHOST:-127.0.0.1}" in 127.0.0.1|localhost) ;; *) echo "Refus : base non locale"; exit 2;; esac
for f in t0[1-7]*.sql t09*.sql; do
  psql -h ${PGHOST:-127.0.0.1} -p ${PGPORT:-54322} -U postgres -X -f 00_harness.sql -f "$f" -f 99_report.sql 2>&1 | grep -E '^(OK|FAIL) '
done
./t08_demo_fuseaux.sh
