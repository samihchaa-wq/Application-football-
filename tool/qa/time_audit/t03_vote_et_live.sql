-- T03 : délai du vote « homme du match » et fenêtre du Live
-- Fixture : le match à venir du club démo, passé en « terminé » avec une validation simulée.
select pg_temp.fake_clock('private.assert_new_match_kickoff_open(date,time without time zone)'::regprocedure);

do $$
declare v_m uuid; v_k timestamptz; v_open timestamptz; v_close timestamptz; v_rows int; r record;
begin
  select id, kickoff_at into v_m, v_k from public.matches where status='a_venir' limit 1;
  -- le coup d'envoi est dans le futur : on le recule pour simuler un match joué
  update public.matches set match_date = date '2026-11-20', match_time = time '20:00' where id = v_m;
  select kickoff_at into v_k from public.matches where id = v_m;
  -- 12 participants présents (condition pour qu'un vote ait des candidats)
  update public.match_sport_participants set final_presence_status = 'present'
   where id in (select id from public.match_sport_participants where match_id = v_m order by id limit 12);
  for r in select * from (values
      ('validé 2 h après le coup d''envoi', interval '2 hours'),
      ('validé 23 h 30 après', interval '23 hours 30 minutes'),
      ('validé le lendemain soir (26 h après)', interval '26 hours'),
      ('validé 3 jours après', interval '72 hours')) t(lbl, delay) loop
    delete from public.match_sport_motm_elections where match_id = v_m;
    delete from public.match_sport_finalizations where match_id = v_m;
    insert into public.match_sport_finalizations(match_id, score_as_grinta, score_adverse, validated_at)
      values (v_m, 2, 1, v_k + r.delay);
    perform private.ensure_match_motm_election(v_m);
    select opens_at, closes_at into v_open, v_close from public.match_sport_motm_elections where match_id = v_m;
    get diagnostics v_rows = row_count;
    perform pg_temp.chk('T03-'||left(r.lbl,12),
      case when v_close is null or v_close - v_open < interval '12 hours' then 'P2' else 'P3' end,
      v_close is not null and v_close - v_open >= interval '12 hours',
      'vote HDM '||r.lbl||' : durée de vote >= 12 h',
      case when v_close is null then 'AUCUN VOTE CRÉÉ, sans message à l''administrateur'
           else 'durée du vote = '||(v_close - v_open) end);
  end loop;
end $$;
