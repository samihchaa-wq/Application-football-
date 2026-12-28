-- Délai de réponse du récap : la PREMIÈRE réponse du joueur, pas sa dernière
-- modification. `availability_updated_at` est réécrit à chaque changement
-- (statut ou commentaire) : une retouche le soir du match comptait 151 h pour
-- une réponse donnée en une minute. À défaut d'historique, on garde la date
-- de la dernière modification.
do $$
declare
  v_name text;
  v_def text;
  v_new text;
begin
  foreach v_name in array array[
    'private.build_year_wrapped(integer)',
    'private.build_season_wrapped(uuid)'
  ] loop
    v_def := pg_get_functiondef(v_name::regprocedure);
    v_new := regexp_replace(
      v_def,
      'participant\.availability_updated_at(\s+-\s)',
      $new$coalesce(
          (
            select min(event.created_at)
            from public.match_sport_participant_events event
            where event.participant_id = participant.id
              and event.event_type = 'availability_changed'
              and event.actor_kind = 'player'
              and event.new_value ->> 'status' in ('available', 'absent')
          ),
          participant.availability_updated_at
        )\1$new$
    );
    if v_new = v_def then
      raise exception '% : délai de réponse introuvable', v_name;
    end if;
    execute v_new;
  end loop;
end;
$$;

-- L'empreinte ne dépend pas de la formule : on l'efface pour que le travail
-- de fond recalcule le récap de l'année.
update public.year_wrapped set source_key = null;
