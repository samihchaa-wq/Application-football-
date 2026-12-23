-- L'adresse du client est obligatoire sur une facture. Un club qui payait sans
-- l'avoir renseignée n'avait donc pas de facture : elle restait en attente
-- d'une action de l'éditeur, même une fois l'adresse ajoutée, et son
-- administrateur lisait seulement « Aucune facture ».
--
-- La facture part maintenant dès que le club renseigne son adresse postale, et
-- le résumé d'abonnement signale qu'elle attend cette adresse. Le parcours de
-- l'éditeur (coordonnées de facturation puis « Émettre ») ne change pas.

create function private.issue_invoices_when_address_known() returns trigger
language plpgsql security definer
set search_path to ''
as $$
declare
  v_id uuid;
begin
  for v_id in
    select invoice.id from public.club_invoices invoice
    where invoice.club_id = new.club_id and invoice.status = 'pending'
    order by invoice.received_on, invoice.created_at
  loop
    -- Ne fait rien tant qu'une autre information manque (vendeur).
    perform private.issue_invoice(v_id);
  end loop;
  return null;
end;
$$;

comment on function private.issue_invoices_when_address_known() is
  'Trigger interne : émet les factures en attente du club dont l''adresse postale vient d''être renseignée.';

revoke all on function private.issue_invoices_when_address_known()
  from public, anon, authenticated;

create trigger club_settings_issue_invoices
  after update of postal_address on public.club_settings
  for each row
  when (new.postal_address is not null
        and new.postal_address is distinct from old.postal_address)
  execute function private.issue_invoices_when_address_known();

create or replace function private.club_subscription_summary() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
declare
  v_sub public.club_subscriptions;
  v_players integer := private.club_billable_players();
  v_state text;
begin
  select * into v_sub
  from public.club_subscriptions sub
  where sub.club_id = private.current_club_id();

  if not found then
    return null;
  end if;

  v_state := case
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() + interval '7 days' then 'trial'
    when v_sub.status = 'trialing' and v_sub.trial_ends_at > now() then 'trial_ending'
    when v_sub.status = 'trialing' then 'to_pay'
    else v_sub.status
  end;

  return jsonb_build_object(
    'state', v_state,
    'status', v_sub.status,
    'trial_ends_at', v_sub.trial_ends_at,
    'trial_days_left', greatest(0, ceil(extract(epoch from v_sub.trial_ends_at - now()) / 86400))::integer,
    'current_period_end', v_sub.current_period_end,
    'billable_players', v_players,
    'base_price_cents', v_sub.base_price_cents,
    'yearly_amount_cents', v_sub.base_price_cents,
    'suspension_on', private.club_suspension_due_at(
      v_sub.status, v_sub.trial_ends_at, v_sub.current_period_end),
    -- Payé, mais la facture attend l'adresse du club.
    'invoice_needs_address', private.club_billing_address(v_sub.club_id) is null
      and exists (
        select 1 from public.club_invoices invoice
        where invoice.club_id = v_sub.club_id and invoice.status = 'pending'
      )
  );
end;
$$;
