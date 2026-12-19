-- AS Grinta, récap 2026 : la notification « Revis ton année » est partie le
-- 12/12, alors que presque aucun joueur n'était encore sur Petit Filet.
-- Décision de Samih (19/12) : la renvoyer à l'ouverture du récap. On efface
-- donc les marqueurs « déjà prévenu » de ce club et de cette année ; le
-- prochain passage du cron, récap ouvert, prévient chaque joueur une fois.
-- Sans effet sur les autres clubs et sur une base qui n'a pas ce club.
begin;

delete from private.year_wrapped_notified
where year = 2026
  and club_id = 'd309a2dd-5060-42e1-9d07-a2153a5f2519';

commit;
