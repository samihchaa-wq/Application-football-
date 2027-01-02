-- Une commission en attente laisse les frais et le net de la période
-- indéterminés. Les autres mouvements gardent leur montant connu.
create or replace function public.platform_ledger(p_from date, p_to date) returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_entries jsonb;
  v_totals jsonb;
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 3700 then
    raise exception 'Période invalide.' using errcode = '22023';
  end if;

  with entries as (
    select
      'payment'::text as kind,
      payment.id,
      payment.received_on as day,
      payment.created_at,
      payment.club_id,
      coalesce(club.name, invoice.buyer_name, 'Club supprimé') as club_name,
      payment.amount_cents as amount_cents,
      payment.method,
      payment.reference,
      payment.note as label,
      case when payment.method = 'carte' then payment.stripe_fee_cents
           else coalesce(payment.stripe_fee_cents, 0) end as fee_cents,
      payment.refunded_cents,
      payment.stripe_receipt_url as receipt_url,
      invoice.number as document_number,
      invoice.status as document_status,
      null::text as period_label
    from public.club_payments payment
    left join public.clubs club on club.id = payment.club_id
    left join public.club_invoices invoice on invoice.payment_id = payment.id
    where payment.received_on between p_from and p_to
    union all
    select
      'refund', refund.id, refund.refunded_on, refund.created_at, refund.club_id,
      coalesce(club.name, refund.buyer_name, 'Club supprimé'),
      -refund.amount_cents, refund.method, null, refund.reason,
      0, 0, null, refund.credit_note_number,
      case when refund.credit_note_number is null then 'pending' else 'issued' end,
      refund.invoice_number
    from private.club_refunds refund
    left join public.clubs club on club.id = refund.club_id
    where refund.refunded_on between p_from and p_to
    union all
    select
      'gift', grant_row.id, private.paris_day(grant_row.created_at), grant_row.created_at,
      grant_row.club_id, coalesce(club.name, 'Club supprimé'),
      0, null, null, grant_row.reason, 0, 0, null, null, null,
      case
        when grant_row.months > 0 and grant_row.days > 0
          then grant_row.months || ' mois et ' || grant_row.days || ' j'
        when grant_row.months > 0 then grant_row.months || ' mois'
        else grant_row.days || ' j'
      end
        || case when grant_row.kind = 'trial_extension' then ' d''essai' else ' offerts' end
        || ', jusqu''au ' || to_char(private.paris_day(grant_row.period_end), 'DD/MM/YYYY')
    from private.club_grants grant_row
    left join public.clubs club on club.id = grant_row.club_id
    where private.paris_day(grant_row.created_at) between p_from and p_to
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'kind', e.kind, 'id', e.id, 'day', e.day, 'club_id', e.club_id,
      'club_name', e.club_name, 'amount_cents', e.amount_cents, 'method', e.method,
      'reference', e.reference, 'label', e.label, 'fee_cents', e.fee_cents,
      'refunded_cents', e.refunded_cents, 'receipt_url', e.receipt_url,
      'document_number', e.document_number, 'document_status', e.document_status,
      'period_label', e.period_label
    ) order by e.day desc, e.created_at desc), '[]'::jsonb),
    jsonb_build_object(
      'collected_cents', coalesce(sum(e.amount_cents) filter (where e.kind = 'payment'), 0),
      'refunded_cents', coalesce(-sum(e.amount_cents) filter (where e.kind = 'refund'), 0),
      'fees_pending', count(*) <> count(e.fee_cents),
      'fees_cents', case when count(*) = count(e.fee_cents)
                         then coalesce(sum(e.fee_cents), 0) end,
      'net_cents', case when count(*) = count(e.fee_cents)
                        then coalesce(sum(e.amount_cents) - sum(e.fee_cents), 0) end,
      'payments', count(*) filter (where e.kind = 'payment'),
      'refunds', count(*) filter (where e.kind = 'refund'),
      'gifts', count(*) filter (where e.kind = 'gift'),
      'by_method', coalesce((
        select jsonb_object_agg(method, total)
        from (
          select e2.method, sum(e2.amount_cents) as total
          from entries e2
          where e2.kind = 'payment'
          group by e2.method
        ) per_method
      ), '{}'::jsonb)
    )
  into v_entries, v_totals
  from entries e;

  return jsonb_build_object('from', p_from, 'to', p_to,
    'entries', v_entries, 'totals', v_totals);
end;
$$;
