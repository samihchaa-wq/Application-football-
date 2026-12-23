-- « Démo 11 » est le club de démonstration (confirmé par le propriétaire le
-- 22/12/2026). Créé par l'inscription normale, il avait l'essai de 30 jours
-- d'un vrai club : suspendu le 27/01/2027, avec un rappel de paiement avant.
-- Même réglage que supabase/demo/club_demo.sql. Sans effet sur une base où ce
-- club n'existe pas.
update public.clubs
set is_demo = true
where id = 'a73e8876-97fe-4ca8-9441-991944510f3c';

update public.club_subscriptions
set status = 'active',
    current_period_end = now() + interval '10 years',
    notes = 'Club de démonstration pour les prospects : ne pas facturer.',
    updated_at = now()
where club_id = 'a73e8876-97fe-4ca8-9441-991944510f3c';
