-- Heure du serveur, lue par l'appli pour corriger l'écart de l'horloge du
-- téléphone (minute du Live, fin des pronostics, délais de suppression).
-- Elle ne décide de rien : les délais restent contrôlés côté base.
-- Retour arrière : drop function public.server_now();

create or replace function public.server_now()
returns timestamptz
language sql
stable
set search_path = ''
as $$ select now(); $$;

revoke all on function public.server_now() from public, anon;
grant execute on function public.server_now() to authenticated;
