begin;

set local search_path = public, extensions, pg_catalog;
select no_plan();

select is(
  private.match_prediction_notification_at('2027-01-12 23:10:00+00'::timestamptz),
  '2027-01-12 21:55:00+00'::timestamptz,
  'match à 00:10 : un rappel existe (22:55 la veille)'
);
select is(
  private.match_prediction_notification_at('2027-01-13 06:00:00+00'::timestamptz),
  '2027-01-12 06:00:00+00'::timestamptz,
  'match à 07:00 : rappel la veille à 07:00, jamais la nuit'
);
select is(
  private.match_prediction_notification_at('2027-01-13 18:00:00+00'::timestamptz),
  '2027-01-13 15:00:00+00'::timestamptz,
  'match du soir : inchangé, 16:00'
);
select ok(
  private.match_prediction_notification_at('2027-01-13 08:30:00+00'::timestamptz)
    <= '2027-01-13 08:30:00+00'::timestamptz - interval '30 minutes',
  'rappel au plus tard 30 min avant le match'
);

select * from finish();
rollback;
