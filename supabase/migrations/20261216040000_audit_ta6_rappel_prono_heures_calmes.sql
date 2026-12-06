-- Audit TA6 : le rappel de pronostic n'existait pas pour un match entre 00:00 et 00:15
-- (borne basse à minuit) et partait à minuit pile pour un match avant 02:00.
-- Règle : rappel à l'heure choisie par le club, au plus tard 30 min avant le match
-- (en pratique T-75 min avec la valeur par défaut), et jamais avant 7 h (heure de Paris) :
-- si l'heure obtenue tombe entre 0 h et 7 h, le rappel part la veille à 7 h.
create or replace function private.match_prediction_notification_at(p_kickoff_at timestamp with time zone)
returns timestamp with time zone
language sql stable strict
set search_path to ''
as $function$
  with base as (
    select least(
      (
        ((p_kickoff_at at time zone 'Europe/Paris')::date
          + make_interval(hours => private.club_rule('prediction_reminder_hour')))
        at time zone 'Europe/Paris'
      ),
      private.match_prediction_closes_at(p_kickoff_at)
        - make_interval(mins => private.club_rule('prediction_reminder_lead_minutes'))
    ) as at
  ),
  calm as (
    select case
      when (base.at at time zone 'Europe/Paris')::time < time '07:00'
        then (((base.at at time zone 'Europe/Paris')::date - 1) + time '07:00') at time zone 'Europe/Paris'
      else base.at
    end as at
    from base
  )
  select greatest(calm.at, private.match_features_open_at(p_kickoff_at)) from calm;
$function$;
