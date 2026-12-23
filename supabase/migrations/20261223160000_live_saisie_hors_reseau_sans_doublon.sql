-- Live : un but saisi sans réseau ne compte plus deux fois.
--
-- Le téléphone du pilote garde ses buts quand le réseau tombe et les envoie au
-- retour. Si un autre a piloté entre-temps, il a pu noter les mêmes : rien ne
-- le disait au premier téléphone, qui les ajoutait en double dès qu'il
-- reprenait la main. « pilot_turn » augmente quand un autre téléphone prend la
-- place, jamais quand le même la reprend : le téléphone compare avant d'envoyer.

alter table public.match_live_sessions
  add column if not exists last_pilot_session_id uuid,
  add column if not exists pilot_turn integer not null default 0;

create or replace function private.count_match_live_pilot_turn()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.last_pilot_session_id := new.pilot_session_id;
  new.pilot_turn := old.pilot_turn + 1;
  return new;
end;
$$;
revoke all on function private.count_match_live_pilot_turn() from public;

drop trigger if exists count_match_live_pilot_turn on public.match_live_sessions;
create trigger count_match_live_pilot_turn
before update of pilot_session_id on public.match_live_sessions
for each row
when (
  new.pilot_session_id is not null
  and new.pilot_session_id is distinct from old.last_pilot_session_id
)
execute function private.count_match_live_pilot_turn();

do $$
declare
  v_def text := pg_get_functiondef('public.get_match_live_state(uuid)'::regprocedure);
  v_old text := '''pilot_is_me'', v_pilot_is_me,';
begin
  if position(v_old in v_def) = 0 then
    raise exception 'get_match_live_state : fin du résultat introuvable';
  end if;
  execute replace(
    v_def,
    v_old,
    v_old || E'\n    ''pilot_turn'', coalesce((\n      select s.pilot_turn from public.match_live_sessions s where s.match_id = p_match_id\n    ), 0),'
  );
end;
$$;
