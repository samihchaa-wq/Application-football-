-- Un club remboursé voit son avoir à côté de ses factures.
--
-- L'avoir (la pièce qui annule tout ou partie d'une facture) n'était lisible
-- que par l'éditeur : le club gardait sa facture, sans aucune trace du
-- remboursement, et il fallait penser à lui envoyer le PDF à la main.
--
-- Lecture seule, réservée aux administrateurs, avoirs émis uniquement : un
-- remboursement dont la facture n'est pas encore partie n'a pas de numéro.
create or replace function public.get_my_club_credit_notes()
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
begin
  if not private.is_admin() then
    raise exception 'Réservé aux administrateurs du club.' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', refund.id,
      'number', refund.credit_note_number,
      'issued_on', refund.credit_note_issued_on,
      'refunded_on', refund.refunded_on,
      'amount_cents', refund.amount_cents,
      'method', refund.method,
      'reason', refund.reason,
      'invoice_number', refund.invoice_number,
      'buyer_name', coalesce(refund.buyer_name, invoice.buyer_name),
      'buyer_address', invoice.buyer_address,
      'seller', invoice.seller
    ) order by refund.credit_note_issued_on desc, refund.credit_note_number desc)
    from private.club_refunds refund
    left join public.club_invoices invoice on invoice.id = refund.invoice_id
    where refund.club_id = (select private.current_club_id())
      and refund.credit_note_number is not null
  ), '[]'::jsonb);
end;
$function$;

alter function public.get_my_club_credit_notes() owner to club_scope;
revoke all on function public.get_my_club_credit_notes() from public, anon;
grant execute on function public.get_my_club_credit_notes() to authenticated;
