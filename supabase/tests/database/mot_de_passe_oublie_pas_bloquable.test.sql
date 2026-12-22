begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

-- « Mot de passe oublié » : un tiers qui demande des e-mails pour l'adresse d'un
-- joueur ne doit pas l'empêcher de recevoir son lien pendant 1 h. Transaction
-- annulée.
create temporary table ctx on commit drop as
select encode(sha256('origine-test'::bytea), 'hex') as origin_hash,
       encode(sha256('victime@club.test'::bytea), 'hex') as email_hash;

select ok(
  public.consume_email_rate_limit(
    (select origin_hash from ctx), (select email_hash from ctx)),
  '1re demande pour l''adresse : acceptée'
);
select ok(
  not public.consume_email_rate_limit(
    (select origin_hash from ctx), (select email_hash from ctx)),
  'une 2e demande immédiate est refusée (pas d''e-mails en rafale)'
);
select ok(
  not public.consume_email_rate_limit(
    (select origin_hash from ctx), (select email_hash from ctx)),
  'une 3e demande est refusée aussi'
);

-- Les demandes refusées ne rallongent pas le blocage : 4 minutes plus tard,
-- la personne concernée reçoit son lien (avant : bloquée 1 h).
update private.email_attempts set attempted_at = now() - interval '4 minutes';
select ok(
  public.consume_email_rate_limit(
    (select origin_hash from ctx), (select email_hash from ctx)),
  'après 4 minutes, une nouvelle demande est acceptée malgré les refus'
);

-- Autre adresse, même réseau : non touchée.
select ok(
  public.consume_email_rate_limit(
    (select origin_hash from ctx),
    encode(sha256('autre@club.test'::bytea), 'hex')),
  'une autre adresse n''est pas affectée'
);

select * from finish();
rollback;
