-- Le nouveau design pour tout le monde (décidé le 28 décembre 2026) : les clubs
-- créés à partir d'aujourd'hui l'ont dès le départ, et aucun club existant ne
-- reste sur l'ancien. Le retour en arrière reste possible club par club.
alter table public.clubs alter column nouveau_design set default true;

-- Les déclencheurs de l'interrupteur font le reste (badges « jours sur
-- l'appli », cotes des matchs à venir). Un club déjà passé n'est pas touché.
update public.clubs set nouveau_design = true where not nouveau_design;
