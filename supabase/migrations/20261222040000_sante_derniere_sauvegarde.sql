-- Santé de la Console : ajoute la date de la dernière sauvegarde (coffre privé)
-- à platform_health(). Lecture seule, réservée au gestionnaire plateforme.
create or replace function public.platform_health() returns jsonb
language plpgsql stable security definer
set search_path to ''
as $$
begin
  if not private.is_platform_operator() then
    raise exception 'Réservé à l''éditeur de l''application.' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'checked_at', now(),
    'clubs', (select count(*) from public.clubs),
    'active_members', (select count(*) from public.profiles where status = 'active'),
    'failed_jobs_last_hour', (
      select count(*) from cron.job_run_details run
      where run.status = 'failed' and run.start_time > now() - interval '1 hour'
    ),
    'push_sent_last_hour', (
      select count(*) from public.push_delivery_log log
      where log.success and log.created_at > now() - interval '1 hour'
    ),
    'push_failed_last_hour', (
      select count(*) from public.push_delivery_log log
      where not log.success and log.created_at > now() - interval '1 hour'
    ),
    'database_bytes', pg_database_size(current_database()),
    'storage_bytes', (
      select coalesce(sum(coalesce((object.metadata ->> 'size')::bigint, 0)), 0)
      from storage.objects object
    ),
    'last_backup_at', (
      select max(object.created_at) from storage.objects object
      where object.bucket_id = 'sauvegardes'
    )
  );
end;
$$;

revoke all on function public.platform_health() from public, anon;
grant execute on function public.platform_health() to authenticated;
