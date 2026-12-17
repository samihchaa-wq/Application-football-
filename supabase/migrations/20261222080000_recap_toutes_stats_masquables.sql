-- Récap de l'année : l'administrateur peut masquer TOUTES les statistiques.
-- Jusqu'ici seules 9 pouvaient l'être ; la série, le duo, les passes, les
-- pronostics, le vote, le supporter et le onze type étaient toujours montrés.
-- On ajoute 7 cases (valeurs 512 à 32768) au réglage existant.
-- Les clubs qui ont déjà un réglage gardent ces 7 statistiques affichées
-- (c'était déjà le cas) : on allume les 7 nouvelles cases chez eux.
begin;

do $$
declare
  v_def text := pg_get_functiondef('private.club_rule_catalogue()'::regprocedure);
  v_new text;
begin
  v_new := replace(
    v_def,
    'Choisir les statistiques du bilan : matchs, résultats, pourcentage de victoires, buts, Homme du match, matchs sans encaisser, postes et polyvalence, réactivité et badges. Une catégorie minimum.',
    'Choisir les statistiques du récap : matchs, résultats, pourcentage de victoires, buts, passes, Homme du match, matchs sans encaisser, postes, réactivité, série, duo, pronostics, vote, supporter, badges et onze type. Une catégorie minimum.'
  );
  v_new := replace(v_new, '''mask'', ''Bilan de saison'', 511, 1, 511, 132', '''mask'', ''Bilan de saison'', 65535, 1, 65535, 132');
  if v_new = v_def or position('65535, 1, 65535, 132' in v_new) = 0
     or position('onze type. Une catégorie minimum' in v_new) = 0 then
    raise exception 'club_rule_catalogue : ligne wrapped_stats_mask introuvable';
  end if;
  execute v_new;
end;
$$;

update private.club_rules
set value = value | 65024
where key = 'wrapped_stats_mask';

commit;
