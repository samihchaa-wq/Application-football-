-- Une photo par maillot : réglage, droits, isolation entre clubs, ménage des
-- fichiers. Base locale jetable uniquement, tout est annulé par ROLLBACK.
begin;
set local search_path = public, extensions, pg_catalog;
select no_plan();
set local pf.skip_last_admin_guard = 'on';

create temporary table k_clubs (label text primary key, id uuid not null) on commit drop;
grant select on k_clubs to authenticated;
insert into k_clubs select 'a', (public.create_club('Photos Alpha', 'PHA', null, null, null, null)).id;
insert into k_clubs select 'b', (public.create_club('Photos Bravo', 'PHB', null, null, null, null)).id;

-- a1 : admin d'Alpha ; a2, a3 : joueurs d'Alpha ; b1 : admin de Bravo.
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
select u.id, u.email,
  jsonb_build_object('first_name', 'Photo', 'last_name', u.nom),
  jsonb_build_object('club_id', c.id)
from (values
  ('5b000000-0000-0000-0000-0000000000a1'::uuid, 'pk-a1@example.invalid', 'Aun', 'a'),
  ('5b000000-0000-0000-0000-0000000000a2'::uuid, 'pk-a2@example.invalid', 'Adeux', 'a'),
  ('5b000000-0000-0000-0000-0000000000a3'::uuid, 'pk-a3@example.invalid', 'Atrois', 'a'),
  ('5b000000-0000-0000-0000-0000000000b1'::uuid, 'pk-b1@example.invalid', 'Bun', 'b')
) as u(id, email, nom, club) join k_clubs c on c.label = u.club;
update public.profiles set status = 'active' where id::text like '5b000000-%';
update public.profiles set role = 'admin'
where id in ('5b000000-0000-0000-0000-0000000000a1', '5b000000-0000-0000-0000-0000000000b1');
update public.clubs set kits = '[
  {"slot":"france","label":"Maillot 1","body":"#AA0000","trim":"#FFFFFF","enabled":true},
  {"slot":"kit_ext","label":"Extérieur","body":"#FFFFFF","trim":"#AA0000","enabled":true}
]' where id in (select id from k_clubs);

do $fixtures$
begin
  perform set_config('app.club_id', (select id::text from k_clubs where label = 'a'), true);
  insert into public.players(id, display_name)
  values ('5b100000-0000-0000-0000-0000000000a1', 'Photo sans compte');
  insert into public.seasons(id, name, status)
  values ('5b200000-0000-0000-0000-0000000000a1', '2026-2027', 'open');
  insert into public.season_players(id, season_id, first_name, last_name, is_active, player_id, photo_url)
  values ('5b300000-0000-0000-0000-0000000000a1', '5b200000-0000-0000-0000-0000000000a1',
          'Sans', 'Compte', true, '5b100000-0000-0000-0000-0000000000a1',
          'season/5b300000-0000-0000-0000-0000000000a1/avatar_other_1.jpg');
  perform set_config('app.club_id', '', true);
end;
$fixtures$;

insert into storage.objects (bucket_id, name, owner_id, metadata)
select 'profile-photos', f, '5b000000-0000-0000-0000-0000000000a1', '{"size": 100}'
from unnest(array[
  '5b000000-0000-0000-0000-0000000000a2/avatar_other_1.jpg',
  '5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg',
  '5b000000-0000-0000-0000-0000000000a2/avatar_other_3.jpg',
  '5b000000-0000-0000-0000-0000000000a2/avatar_other_4.jpg',
  'season/5b300000-0000-0000-0000-0000000000a1/avatar_other_1.jpg',
  'season/5b300000-0000-0000-0000-0000000000a1/avatar_other_2.jpg'
]) f;

create function pg_temp.fichiers(p_dossier text) returns text language sql security definer as $$
  select string_agg(split_part(name, '/', array_length(string_to_array(name, '/'), 1)), ',' order by name)
  from storage.objects where bucket_id = 'profile-photos' and name like p_dossier || '/%';
$$;
create function pg_temp.act_as(p_id text) returns void language sql as $$
  select set_config('request.jwt.claims',
    format('{"sub":"%s","role":"authenticated","aud":"authenticated"}', p_id), true);
$$;
create function pg_temp.pose(p_fichier text, p_slot text default 'kit_ext') returns void language sql as $$
  select public.set_player_kit_photo('5b000000-0000-0000-0000-0000000000a2', null, p_slot, p_fichier);
$$;

-- ---------------------------------------------------------------- réglage
select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a2');
set local role authenticated;
select is(public.get_kit_photos(), '{"mode": "single", "photos": {}}'::jsonb, 'une seule photo au départ');
select throws_ok($$select public.admin_set_player_photo_mode('per_kit')$$, '42501', null, 'un joueur ne change pas le réglage');
select throws_ok($$select 1 from public.player_kit_photos$$, '42501', null, 'la table ne se lit pas directement');
update public.profiles set photo_url = '5b000000-0000-0000-0000-0000000000a2/avatar_other_1.jpg'
where id = '5b000000-0000-0000-0000-0000000000a2';
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg')$$,
  '22023', null, 'une seule photo : pas de photo par maillot');

select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a1');
select throws_ok($$select public.admin_set_player_photo_mode('autre')$$, '22023', null, 'choix inconnu refusé');
select is(public.admin_set_player_photo_mode('drawn_kit'), 'drawn_kit', 'l''admin choisit le maillot dessiné');
select is(public.admin_set_player_photo_mode('per_kit'), 'per_kit', 'puis une photo par maillot');
reset role;
select is((select player_photo_mode from public.clubs where id = (select id from k_clubs where label = 'b')),
  'single', 'l''autre club ne bouge pas');
-- Les fichiers de l'essai, effacés par le ménage du changement de photo.
insert into storage.objects (bucket_id, name, owner_id, metadata)
select 'profile-photos', '5b000000-0000-0000-0000-0000000000a2/avatar_other_' || n || '.jpg',
  '5b000000-0000-0000-0000-0000000000a2', '{"size": 100}' from generate_series(1, 4) n
on conflict do nothing;

-- ---------------------------------------------------------------- droits
select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a2');
set local role authenticated;
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a3/avatar_other_2.jpg')$$,
  '42501', null, 'pas la photo d''un autre');
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/../x/a.jpg')$$,
  '42501', null, 'pas de remontée de dossier');
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg', 'kit_autre')$$,
  '22023', null, 'maillot inconnu refusé');
select throws_ok($$select public.set_player_kit_photo('5b000000-0000-0000-0000-0000000000a3', null, 'kit_ext', null)$$,
  '42501', null, 'un joueur ne touche pas aux photos d''un autre');
select throws_ok($$select public.set_player_kit_photo(null, '5b300000-0000-0000-0000-0000000000a1', 'kit_ext', null)$$,
  '42501', null, 'ni à celles d''un joueur sans compte');
select throws_ok($$select public.set_player_kit_photo(null, null, 'kit_ext', null)$$,
  '22023', null, 'il faut un joueur');
select lives_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg')$$,
  'le joueur met sa photo du maillot extérieur');
select is(public.get_kit_photos() #>> '{photos,5b000000-0000-0000-0000-0000000000a2,kit_ext}',
  '5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg', 'elle est rendue');

select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a1');
select throws_ok(
  $$select public.set_player_kit_photo('5b000000-0000-0000-0000-0000000000a3', null, 'kit_ext', '5b000000-0000-0000-0000-0000000000a3/avatar_other_2.jpg')$$,
  '22023', null, 'il faut d''abord la photo du Maillot 1');
select lives_ok(
  $$select public.set_player_kit_photo(null, '5b300000-0000-0000-0000-0000000000a1', 'kit_ext', 'season/5b300000-0000-0000-0000-0000000000a1/avatar_other_2.jpg')$$,
  'l''admin la met pour un joueur sans compte');

select pg_temp.act_as('5b000000-0000-0000-0000-0000000000b1');
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_2.jpg')$$,
  'PT404', null, 'un admin d''un autre club ne peut rien');
select throws_ok($$select pg_temp.pose(null)$$, 'PT404', null, 'ni retirer');
select is(public.get_kit_photos(), '{"mode": "single", "photos": {}}'::jsonb, 'ni voir');

-- ---------------------------------------------------------------- fichiers
select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a2');
update public.profiles set photo_url = '5b000000-0000-0000-0000-0000000000a2/avatar_other_3.jpg'
where id = '5b000000-0000-0000-0000-0000000000a2';
select is(pg_temp.fichiers('5b000000-0000-0000-0000-0000000000a2'),
  'avatar_other_2.jpg,avatar_other_3.jpg',
  'changer la photo habituelle garde celle des autres maillots');
reset role;
insert into storage.objects (bucket_id, name, owner_id, metadata) values
  ('profile-photos', '5b000000-0000-0000-0000-0000000000a2/avatar_other_4.jpg',
   '5b000000-0000-0000-0000-0000000000a2', '{"size": 100}');
set local role authenticated;
select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_4.jpg');
select is(pg_temp.fichiers('5b000000-0000-0000-0000-0000000000a2'),
  'avatar_other_3.jpg,avatar_other_4.jpg', 'la photo remplacée est effacée');
select is(jsonb_array_length(public.export_my_data() -> 'player_kit_photos'), 1,
  'elle est dans « Télécharger mes données »');
reset role;

-- ------------------------------------------------- maillot par défaut changé
select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a1');
update public.profiles set photo_url = '5b000000-0000-0000-0000-0000000000a1/avatar_other_1.jpg' where id = '5b000000-0000-0000-0000-0000000000a1';
insert into storage.objects (bucket_id, name, owner_id, metadata)
select 'profile-photos', '5b000000-0000-0000-0000-0000000000a1/avatar_other_' || n || '.jpg', '5b000000-0000-0000-0000-0000000000a1', '{"size": 100}'
from generate_series(1, 2) n;
create function pg_temp.par_defaut(p_slot text) returns void language sql as $$
  select public.admin_update_club_kits((
    select jsonb_agg(kit order by kit ->> 'slot' <> p_slot, rang)
    from public.clubs, jsonb_array_elements(kits) with ordinality as e(kit, rang)
    where id = (select id from k_clubs where label = 'a')));
$$;
create function pg_temp.photos(p_id uuid) returns text language sql security definer as $$
  select concat_ws(' ', split_part(p.photo_url, '_', 3),
    (select string_agg(k.kit_slot || '=' || split_part(k.photo_path, '_', 3), ' ' order by k.kit_slot)
     from public.player_kit_photos k where k.profile_id = p.id))
  from public.profiles p where p.id = p_id;
$$;
select pg_temp.act_as('5b000000-0000-0000-0000-0000000000a1');
set local role authenticated;
select throws_ok($$select pg_temp.pose('5b000000-0000-0000-0000-0000000000a2/avatar_other_4.jpg', 'france')$$,
  '22023', null, 'le maillot par défaut garde la photo habituelle');
select pg_temp.par_defaut('kit_ext');
select is(pg_temp.photos('5b000000-0000-0000-0000-0000000000a2'), '4.jpg france=3.jpg', 'chaque photo reste avec son maillot');
select is(pg_temp.fichiers('5b000000-0000-0000-0000-0000000000a2'), 'avatar_other_3.jpg,avatar_other_4.jpg', 'aucun fichier perdu');
select is(pg_temp.photos('5b000000-0000-0000-0000-0000000000a1'), '1.jpg france=1.jpg', 'une seule photo : elle sert aux deux');
update public.profiles set photo_url = '5b000000-0000-0000-0000-0000000000a1/avatar_other_2.jpg' where id = '5b000000-0000-0000-0000-0000000000a1';
select is(pg_temp.fichiers('5b000000-0000-0000-0000-0000000000a1'), 'avatar_other_1.jpg,avatar_other_2.jpg',
  'la nouvelle photo n''efface pas celle de l''ancien maillot');
select is((select split_part(photo_url, '/', 3) from public.season_players
           where id = '5b300000-0000-0000-0000-0000000000a1'),
  'avatar_other_2.jpg', 'un joueur sans compte aussi');
select pg_temp.par_defaut('france');
select is(pg_temp.photos('5b000000-0000-0000-0000-0000000000a2'), '3.jpg kit_ext=4.jpg', 'et dans l''autre sens');
select is(pg_temp.photos('5b000000-0000-0000-0000-0000000000a1'), '1.jpg kit_ext=2.jpg', 'pour tout le monde');
reset role;

select set_config('request.jwt.claims', '', true);
select set_config('app.club_id', (select id::text from k_clubs where label = 'a'), true);
update public.season_players set photo_url = null
where id = '5b300000-0000-0000-0000-0000000000a1';
select is(pg_temp.fichiers('season/5b300000-0000-0000-0000-0000000000a1'), null,
  'photo effacée (anonymisation) : tous ses fichiers partent');
select is((select count(*)::int from public.player_kit_photos where season_player_id is not null), 0,
  'et ses lignes aussi');
update public.profiles set status = 'archived' where id = '5b000000-0000-0000-0000-0000000000a2';
select is(pg_temp.fichiers('5b000000-0000-0000-0000-0000000000a2'), null,
  'compte archivé : tous ses fichiers partent');
select is((select count(*)::int from public.player_kit_photos where profile_id = '5b000000-0000-0000-0000-0000000000a2'), 0, 'et ses lignes aussi');

select * from finish();
rollback;
