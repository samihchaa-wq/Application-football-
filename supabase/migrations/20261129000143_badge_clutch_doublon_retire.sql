-- « Clutch » fait doublon avec « Buteur décisif » (exploit_but_vainqueur_tardif).
-- Retiré des modèles des futurs clubs et des clubs existants, sauf AS Grinta
-- qui garde ses 93 badges. Aucun club hors AS Grinta ne l'avait attribué.

delete from private.badge_templates where code = 'custom_clutch_1790198314443';

delete from public.badges
where code = 'custom_clutch_1790198314443'
  and club_id not in (
    select id from public.clubs
    where id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519' or name = 'AS Grinta'
  );
