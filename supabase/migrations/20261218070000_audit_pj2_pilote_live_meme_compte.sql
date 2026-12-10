-- Audit parcours du 10/12/2026 : PJ2.
-- Fermer la page du Live sans « Quitter » laissait la place de pilote prise
-- ~60 s : le même compte voyait « Quelqu'un d'autre pilote » et devait
-- confirmer une prise de main. Le signe de vie part toutes les 15 s : pour le
-- MÊME compte sur une autre page, la place est considérée libre après 25 s
-- sans signe de vie (un battement manqué). Un autre compte reste bloqué 60 s,
-- et un second téléphone ne vole jamais une place encore vivante.
begin;

do $migration$
declare
  v_def text;
  -- Parenthèses obligatoires dans le IF : sinon le « then » du CASE ferme la condition.
  v_anchor_claim constant text := $anchor$     and v_heartbeat_at >= now() - interval '60 seconds' then$anchor$;
  v_anchor_state constant text := $anchor$      and v_heartbeat_at >= now() - interval '60 seconds';
    v_pilot_is_me :=$anchor$;
begin
  select pg_get_functiondef(
    'public.claim_match_live_pilot(uuid,integer)'::regprocedure
  ) into v_def;
  if position(v_anchor_claim in v_def) = 0 then
    raise exception 'PJ2 : point d''insertion introuvable dans claim_match_live_pilot';
  end if;
  v_def := replace(v_def, v_anchor_claim,
$added$     and v_heartbeat_at >= now() - (case
       when (select s.pilot_profile_id
             from public.match_live_sessions s
             where s.match_id = p_match_id) is not distinct from v_actor
         then interval '25 seconds'
       else interval '60 seconds'
     end) then$added$);
  execute v_def;

  select pg_get_functiondef(
    'public.get_match_live_state(uuid)'::regprocedure
  ) into v_def;
  if position(v_anchor_state in v_def) = 0 then
    raise exception 'PJ2 : point d''insertion introuvable dans get_match_live_state';
  end if;
  v_def := replace(v_def, v_anchor_state,
$added$      and v_heartbeat_at >= now() - case
        when v_pilot_profile_id is not distinct from v_actor
          and v_pilot_session_id is distinct from v_session_id
          then interval '25 seconds'
        else interval '60 seconds'
      end;
    v_pilot_is_me :=$added$);
  execute v_def;
end;
$migration$;

commit;
