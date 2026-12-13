-- T05 : fin / début de saison (rôle administrateur simulé)
select set_config('request.jwt.claims','{"sub":"de000000-0000-4000-8000-000000000000","role":"authenticated","aud":"authenticated"}', true) \g /dev/null
-- T05a nom de saison déduit d'une date : bascule au 1er juillet
select pg_temp.chk('T05a','P3',
  private.history_season_name(date '2027-06-30')='2026-2027' and private.history_season_name(date '2027-07-01')='2027-2028'
  and private.history_season_name(date '2028-02-29')='2027-2028' and private.history_season_name(date '2026-12-31')='2026-2027'
  and private.history_season_name(date '2027-01-01')='2026-2027',
  'nom de saison: 30 juin / 1er juillet / 29 février / 31 déc. / 1er janv.', '');

do $$
declare v_old uuid; v_new uuid; v_new2 uuid; n_before int; n_after int; st text; k int; w int; j record; m uuid;
begin
  select id into v_old from public.seasons where status='open';
  select id into m from public.matches where status='a_venir' limit 1;
  select count(*) into n_before from public.season_players where season_id = v_old;
  -- T05e : le serveur doit refuser d'ouvrir la saison suivante tant qu'un match est à venir
  begin
    set local role authenticated;
    perform public.open_or_create_season('2027-2028');
    reset role;
    perform pg_temp.chk('T05e','P2', false, 'ouvrir la saison suivante avec un match encore à venir est refusé', 'accepté : match resté dans une saison archivée');
  exception when others then
    reset role;
    perform pg_temp.chk('T05e','P3', true, 'ouvrir la saison suivante avec un match à venir : refusé', sqlerrm);
  end;
  update public.matches set status = 'annule' where id = m;   -- on libère la saison pour la suite
  set local role authenticated;
  v_new := public.open_or_create_season('2027-2028');
  v_new2 := public.open_or_create_season('2027-2028');   -- 2e appel (double clic / reprise)
  reset role;
  perform pg_temp.chk('T05b','P3', v_new = v_new2, 'ouvrir deux fois la saison 2027-2028 : même saison, pas de doublon', v_new||' / '||v_new2);
  select status into st from public.seasons where id = v_old;
  perform pg_temp.chk('T05c','P3', st='archived', 'ancienne saison archivée à l''ouverture de la suivante', st);
  select count(*) into k from public.season_players where season_id = v_new;
  perform pg_temp.chk('T05d','P3', k = n_before, 'effectif recopié dans la nouvelle saison (sans doublon)', 'ancienne='||n_before||' nouvelle='||k);
  -- bilan de saison : traitement 2 fois
  select * into j from private.season_wrapped_jobs where season_id = v_old;
  perform pg_temp.chk('T05f','P3', j.season_id is not null, 'bilan de saison planifié à l''archivage', coalesce(row_to_json(j)::text,'aucune tâche'));
  begin
    w := private.process_season_wrapped_jobs();
    perform pg_temp.chk('T05g','P3', w >= 1, 'bilan de saison construit au 1er passage', 'traités='||w);
    w := private.process_season_wrapped_jobs();
    perform pg_temp.chk('T05h','P3', w = 0, 'bilan de saison : 2e passage ne refait rien', 'traités='||w);
  exception when others then
    perform pg_temp.chk('T05g','P2', false, 'bilan de saison : exécution', sqlerrm);
  end;
  -- réouverture de la saison archivée
  begin
    set local role authenticated;
    perform public.open_or_create_season('2026-2027');
    reset role;
    perform pg_temp.chk('T05i','P3', true, 'réouvrir la saison précédente (info)', 'autorisé si aucune donnée de compétition');
  exception when others then
    reset role;
    perform pg_temp.chk('T05i','P3', true, 'réouvrir la saison précédente (info)', 'refusé : '||sqlerrm);
  end;
end $$;
reset role;
