-- T09 : un seul match par jour et par club (index unique sur club_id + match_date)
do $$
declare v_m uuid; v_season uuid; v_opp uuid; ok_a boolean; e text;
begin
  select id, season_id, opponent_id into v_m, v_season, v_opp from public.matches where status='a_venir' limit 1;
  update public.matches set match_date = date '2027-05-08', match_time = time '10:00' where id = v_m;
  -- 2e match le même jour (journée de tournoi)
  begin
    insert into public.matches(season_id, opponent_id, match_date, match_time, location, status, match_type)
    values (v_season, v_opp, date '2027-05-08', time '15:00', 'domicile', 'a_venir', 'championnat');
    ok_a := true;
  exception when others then ok_a := false; e := sqlerrm; end;
  perform pg_temp.chk('T09a','P3', ok_a, 'deux matchs le même jour (tournoi, double rencontre) possibles',
    'refusé par la base : '||coalesce(e,''));
  -- match à 23:30 le 8 puis match à 00:30 le 9 : autorisé
  begin
    insert into public.matches(season_id, opponent_id, match_date, match_time, location, status, match_type)
    values (v_season, v_opp, date '2027-05-09', time '00:30', 'domicile', 'a_venir', 'championnat');
    ok_a := true;
  exception when others then ok_a := false; e := sqlerrm; end;
  perform pg_temp.chk('T09b','P3', ok_a, 'match le lendemain à 00:30 (nuit à cheval sur deux jours) accepté', coalesce(e,''));
end $$;
