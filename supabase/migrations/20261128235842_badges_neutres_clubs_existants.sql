-- Badges neutres pour les clubs existants, sauf AS Grinta.
--
-- 20261203010000 a nettoyé les modèles des futurs clubs, mais les clubs déjà
-- créés (FC Démo) gardaient les blagues internes d'AS Grinta. On leur
-- applique le même nettoyage. AS Grinta garde ses 93 badges intacts.
-- Aucun des badges supprimés n'était attribué au moment de l'écriture.

-- 1. Blagues internes, doublons et badges moqueurs.
delete from public.badges
where club_id not in (
    select id from public.clubs
    where id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519' or name = 'AS Grinta'
  )
  and code in (
    'custom_la_glissade_1790198393809',
    'custom_la_ligna_amarilla_1790198849385',
    'custom_mal_chauff_1790198442991',
    'custom_c_est_dans_l_lan_1790726366134',
    'custom_voy_a_marcar_1790725466122',
    'custom_gardien_d_un_soir_1790198294777',
    'custom_le_malchanceux_1790198253832',
    'custom_le_boucher_1790198376585',
    'custom_le_plongeur_1790198344854'
  );

-- 2. « Tête de Boli » cite une personne réelle.
update public.badges
set name = 'Tête du défenseur'
where club_id not in (
    select id from public.clubs
    where id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519' or name = 'AS Grinta'
  )
  and code = 'custom_t_te_de_boli_1790694926988';

-- 3. Description vide affichée « Custom ».
update public.badges
set description = 'Sauver sur la ligne un but qui semblait tout fait.'
where club_id not in (
    select id from public.clubs
    where id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519' or name = 'AS Grinta'
  )
  and code = 'custom_sauvetage_in_extremis_1790725531858'
  and coalesce(btrim(description), '') = '';

-- 4. Emoji du coach : celui des modèles plutôt que le clin d'œil d'AS Grinta.
update public.badges
set emoji = '📋'
where club_id not in (
    select id from public.clubs
    where id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519' or name = 'AS Grinta'
  )
  and code = 'role_coach'
  and emoji = '👨‍🦲';
