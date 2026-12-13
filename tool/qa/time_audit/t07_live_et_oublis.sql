-- T07 : fenêtre du Live (ouverture à T-15) et match oublié (jamais validé)
select set_config('request.jwt.claims','{"sub":"de000000-0000-4000-8000-000000000000","role":"authenticated","aud":"authenticated"}', true) \g /dev/null
select pg_temp.fake_clock('private.open_match_live_workspace(uuid,integer)'::regprocedure);
create or replace function pg_temp.set_clock(t timestamptz) returns void language sql as $$ select set_config('fc.now', t::text, true) $$;

do $$
declare v_m uuid; k timestamptz; ok1 boolean; ok2 boolean; e1 text; e2 text;
begin
  select id into v_m from public.matches where status='a_venir' limit 1;
  update public.matches set match_date = date '2027-03-28', match_time = time '15:00' where id = v_m;   -- jour du changement d'heure
  select kickoff_at into k from public.matches where id = v_m;
  perform pg_temp.set_clock(k - interval '15 minutes 1 second');
  begin perform private.open_match_live_workspace(v_m, 90); ok1 := true; exception when others then ok1 := false; e1 := sqlerrm; end;
  delete from public.match_live_sessions where match_id = v_m;
  perform pg_temp.set_clock(k - interval '15 minutes');
  begin perform private.open_match_live_workspace(v_m, 90); ok2 := true; exception when others then ok2 := false; e2 := sqlerrm; end;
  perform pg_temp.chk('T07a','P3', not ok1 and ok2, 'Live : fermé à T-15 min 1 s, ouvert à T-15 min pile (jour de changement d''heure)',
     'avant='||coalesce(e1,'ouvert')||' / pile='||coalesce(e2,'ouvert'));
  -- coup d'envoi 15:00 Paris = 14:00 UTC le 28/03/2027 (heure d'été) : 1 h de décalage si le fuseau était mal géré
  perform pg_temp.chk('T07b','P3', k = '2027-03-28 13:00:00+00', 'coup d''envoi 15:00 le 28/03/2027 = 13:00 UTC', k::text);
end $$;
reset role;

-- T07c match jamais validé : aucune tâche ne le referme, et il bloque la saison suivante
do $$
declare v_m uuid; st text; r text; before_st text;
begin
  select id into v_m from public.matches where status='a_venir' limit 1;
  update public.matches set match_date = date '2026-12-03', match_time = time '15:00', match_type='championnat' where id = v_m;
  perform private.finish_due_internal_matches(now());
  perform private.process_sport_availability_notifications(now());
  perform private.process_match_motm_jobs(now());
  perform private.process_due_waitlist_credits();
  select status into st from public.matches where id = v_m;
  begin
    set local role authenticated;
    perform public.open_or_create_season('2027-2028');
    reset role; r := 'accepté';
  exception when others then reset role; r := sqlerrm; end;
  perform pg_temp.chk('T07c','P2', st <> 'a_venir',
    'match du 03/12 jamais validé (2 jours plus tard) : refermé automatiquement ou signalé',
    'statut='||st||' ; aucune tâche ne le ferme ; ouverture de la saison suivante : '||r);
end $$;
