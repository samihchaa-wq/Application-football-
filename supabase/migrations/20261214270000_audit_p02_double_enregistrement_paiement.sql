-- Audit P02 : un paiement ne peut plus être enregistré deux fois par erreur
-- (double clic, rechargement de la page, deux onglets).
--
--  * même référence déjà enregistrée pour le même club : refusé ;
--  * sans référence : même montant, même mode, même date de réception pour le
--    même club dans les 2 dernières minutes : refusé.
-- Le reste de la fonction est identique à la version en production.

create or replace function public.platform_record_manual_payment(
  p_club_id uuid,
  p_amount_cents integer,
  p_method text,
  p_received_on date,
  p_note text default null::text,
  p_reference text default null::text
) returns jsonb
language plpgsql security definer
set search_path to ''
as $$
declare
  v_result jsonb;
  v_reference text := nullif(btrim(coalesce(p_reference, '')), '');
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if v_reference is not null and char_length(v_reference) > 120 then
    raise exception 'Référence trop longue (120 caractères au plus).' using errcode = '22023';
  end if;

  if v_reference is not null and exists (
    select 1 from public.club_payments payment
    where payment.club_id = p_club_id and payment.reference = v_reference
  ) then
    raise exception 'Ce paiement est déjà enregistré (même référence).' using errcode = '22023';
  end if;
  if v_reference is null and exists (
    select 1 from public.club_payments payment
    where payment.club_id = p_club_id
      and payment.amount_cents = p_amount_cents
      and payment.method = p_method
      and payment.received_on = p_received_on
      and payment.created_at > now() - interval '2 minutes'
  ) then
    raise exception 'Un paiement identique vient d''être enregistré : vérifie la liste avant de recommencer.' using errcode = '22023';
  end if;

  v_result := public.platform_record_offline_payment(
    p_club_id, p_amount_cents, p_method, p_received_on, p_note);

  if v_reference is not null then
    update public.club_payments
    set reference = v_reference
    where id = (
      select id from public.club_payments
      where club_id = p_club_id
      order by created_at desc
      limit 1
    );
  end if;
  return v_result;
end;
$$;
