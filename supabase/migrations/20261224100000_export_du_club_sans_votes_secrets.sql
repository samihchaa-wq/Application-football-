-- L'export des données du club ne dit plus qui a voté pour qui.
--
-- Avant : le fichier remis à l'administrateur prenait toutes les tables du
-- club telles quelles. On y lisait le bulletin de chacun (homme du match,
-- Ballon d'or) alors que l'application promet « Ton vote reste secret », les
-- pronostics des autres avant la fin du match, et la note interne de l'éditeur
-- sur le club, que l'application ne montre à personne du club.
--
-- Maintenant : l'export suit les mêmes règles que l'application.
--   * bulletins et « qui vote le plus pour toi » : jamais exportés. Les
--     résultats, eux, le sont : nombre de voix par joueur et par match, et par
--     catégorie une fois la cérémonie terminée ;
--   * pronostics : seulement ceux des matchs terminés ;
--   * factures : seulement celles qui sont émises ;
--   * notes de l'éditeur, références Stripe et frais, identifiants de session
--     du Live : retirés.
CREATE OR REPLACE FUNCTION public.admin_export_club_data()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_club uuid := (select private.current_club_id());
  v_result jsonb := jsonb_build_object(
    'exported_at', now(),
    'club_id', v_club
  );
  v_table text;
  v_rows jsonb;
  v_excluded text[] := array[
    -- Clés techniques ou jetons.
    'profiles', 'push_subscriptions', 'push_delivery_log', 'calendar_subscriptions',
    'calendar_match_tombstones', 'feature_flag_change_signals', 'shared_data_change_signals',
    -- Bulletins secrets : qui a voté pour qui.
    'match_sport_motm_votes', 'year_ceremony_votes', 'year_wrapped_vote'
  ];
  -- Réservé à l'éditeur, ou purement technique.
  v_hidden text[] := array[
    'notes', 'note', 'recorded_by', 'stripe_customer_id', 'stripe_subscription_id',
    'stripe_checkout_session_id', 'stripe_payment_intent_id', 'stripe_fee_cents',
    'pilot_session_id', 'last_pilot_session_id'
  ];
begin
  if not (select private.is_admin()) then
    raise exception 'Réservé aux administrateurs.' using errcode = '42501';
  end if;

  -- Membres : sans adresse technique ni indicateurs internes.
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id, 'first_name', p.first_name, 'last_name', p.last_name,
    'surnom', p.surnom, 'email', p.email, 'username', p.username,
    'role', p.role, 'status', p.status, 'is_goalkeeper', p.is_goalkeeper,
    'created_at', p.created_at
  ) order by p.created_at), '[]'::jsonb)
  into v_rows
  from public.profiles p
  where p.club_id = v_club;
  v_result := v_result || jsonb_build_object('profiles', v_rows);

  for v_table in
    select c.table_name::text
    from information_schema.columns c
    join information_schema.tables t
      on t.table_schema = c.table_schema and t.table_name = c.table_name
     and t.table_type = 'BASE TABLE'
    where c.table_schema = 'public' and c.column_name = 'club_id'
      and c.table_name <> all (v_excluded)
    order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(t) - $2), ''[]''::jsonb) from public.%I t where t.club_id = $1',
      v_table
    ) || case v_table
      when 'match_predictions' then
        ' and exists (select 1 from public.matches m where m.id = t.match_id'
        ' and m.status in (''termine'', ''archive''))'
      when 'club_invoices' then ' and t.status = ''issued'''
      else ''
    end
    into v_rows using v_club, v_hidden;
    v_result := v_result || jsonb_build_object(v_table, v_rows);
  end loop;

  -- Ballon d'or : les voix par catégorie, une fois la cérémonie terminée.
  select coalesce(jsonb_agg(to_jsonb(tally)
    order by tally.year, tally.category, tally.votes desc, tally.candidate_profile_id), '[]'::jsonb)
  into v_rows
  from (
    select vote.year, vote.category, vote.candidate_profile_id, count(*)::integer as votes
    from public.year_ceremony_votes vote
    where vote.club_id = v_club
      and (select phase.phase from private.year_ceremony_phase(vote.year) phase) = 'closed'
    group by vote.year, vote.category, vote.candidate_profile_id
  ) tally;
  return v_result || jsonb_build_object('year_ceremony_results', v_rows);
end;
$function$;
