-- EXP-01 : les alertes éditeur peuvent partir vers plusieurs adresses.
-- L'adresse de contact (factures) reste utilisée ; la liste alert_emails
-- s'y ajoute. Les adresses ne sont PAS écrites dans le dépôt : elles sont
-- saisies directement en base.
alter table private.invoice_settings
  add column if not exists alert_emails text[] not null default '{}';

create or replace function private.notify_publisher(p_subject text, p_text text)
returns void
language plpgsql security definer
set search_path to ''
as $$
declare
  v_token text;
  v_to text;
  v_list text[];
begin
  select array(
    select distinct lower(btrim(a))
    from unnest(
      coalesce(s.alert_emails, '{}') || array[coalesce(s.contact_email, '')]
    ) as a
    where btrim(a) <> ''
  ) into v_list
  from private.invoice_settings s;
  if v_list is null or cardinality(v_list) = 0 then
    return;
  end if;
  select secret.decrypted_secret into v_token
  from private.vault_secrets() secret
  where secret.name = 'push_internal_token';
  if v_token is null then
    return;
  end if;
  foreach v_to in array v_list loop
    perform private.http_post(
      url := private.edge_function_url('account-email'),
      body := jsonb_build_object(
        'action', 'platform-alert',
        'recipient', v_to,
        'subject', p_subject,
        'text', p_text
      ),
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-push-token', v_token
      ),
      timeout_milliseconds := 10000
    );
  end loop;
exception when others then
  raise warning 'notify_publisher: %', sqlerrm;
end;
$$;

alter function private.notify_publisher(text, text) owner to postgres;
revoke all on function private.notify_publisher(text, text) from public, anon, authenticated;
