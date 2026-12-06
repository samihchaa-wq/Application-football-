begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into public.clubs (id, name, short_name, invite_code, status)
values ('98000000-0000-0000-0000-0000000000c1', 'Club PW10', 'PWT', 'PWTENAAB', 'active');
insert into public.seasons (id, name, status, club_id)
values ('98000000-0000-0000-0000-0000000000e1', '2032-2033', 'open', '98000000-0000-0000-0000-0000000000c1');
insert into public.season_players (id, season_id, first_name, last_name, is_coach, club_id) values
  ('98000000-0000-0000-0000-0000000000a1', '98000000-0000-0000-0000-0000000000e1', 'Joueur', 'Un', false, '98000000-0000-0000-0000-0000000000c1'),
  ('98000000-0000-0000-0000-0000000000a2', '98000000-0000-0000-0000-0000000000e1', 'Coach', 'Deux', true, '98000000-0000-0000-0000-0000000000c1');
insert into public.sport_waitlist_entries (season_id, season_player_id, position, club_id) values
  ('98000000-0000-0000-0000-0000000000e1', '98000000-0000-0000-0000-0000000000a2', 1, '98000000-0000-0000-0000-0000000000c1'),
  ('98000000-0000-0000-0000-0000000000e1', '98000000-0000-0000-0000-0000000000a1', 2, '98000000-0000-0000-0000-0000000000c1');

select is(
  (select jsonb_array_length(private.sport_waitlist_payload('98000000-0000-0000-0000-0000000000e1')->'entries')),
  1,
  'le coach n''apparaît pas dans la liste d''attente (joueur comme admin)'
);
select is(
  private.sport_waitlist_payload('98000000-0000-0000-0000-0000000000e1')->'entries'->0->>'first_name',
  'Joueur',
  'seul le joueur de rotation reste'
);

select is(
  private.sport_waitlist_payload('98000000-0000-0000-0000-0000000000e1')->'coaches'->0->>'first_name',
  'Coach',
  'le coach est renvoyé à part, dans « coaches »'
);
select is(
  (private.sport_waitlist_payload('98000000-0000-0000-0000-0000000000e1')->'coaches'->0) ? 'position',
  false,
  'sans numéro de position'
);

select * from finish();
rollback;
