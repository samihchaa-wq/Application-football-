create or replace function pg_temp.mk(u text, fn text, ln text, club uuid, r text, st text) returns uuid language plpgsql as $$
declare nid uuid := gen_random_uuid(); em text := u||'@comptes.club-app.local';
begin
  insert into auth.users (instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at,confirmation_token,recovery_token,email_change_token_new,email_change)
  values ('00000000-0000-0000-0000-000000000000',nid,'authenticated','authenticated',em,extensions.crypt('AuditLocal#2026x',extensions.gen_salt('bf')),now(),
   jsonb_build_object('provider','email','providers',jsonb_build_array('email'),'club_id',club), jsonb_build_object('first_name',fn,'last_name',ln),now(),now(),'','','','');
  insert into auth.identities(provider_id,user_id,identity_data,provider,last_sign_in_at,created_at,updated_at)
  values (nid::text,nid,jsonb_build_object('sub',nid::text,'email',em,'email_verified',true),'email',now(),now(),now());
  update public.profiles set role=r,status=st,username=u,password_set=true,terms_version='2026-12-01',terms_accepted_at=now(),age_confirmation='15_or_more' where profiles.id=nid;
  return nid;
end $$;
do $$ declare c uuid := (select id from clubs where name='FC Démo'); b uuid;
begin
  perform pg_temp.mk('joueur2','Paul','Deux',c,'pronostiqueur','active');
  perform pg_temp.mk('joueur3','Léa','Trois',c,'pronostiqueur','active');
  perform pg_temp.mk('admin2','Anna','Adjointe',c,'admin','active');
  perform pg_temp.mk('invite1','Ivan','Invite',c,'pronostiqueur','pending');
  select id into b from public.create_club('Club B Isolé','CLB');
  perform pg_temp.mk('adminb','Bob','Autreclub',b,'admin','active');
end $$;
select username, role, status, club_id from profiles where username in ('joueur2','joueur3','admin2','invite1','adminb');
