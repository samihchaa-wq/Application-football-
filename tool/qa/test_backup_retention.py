import unittest
from datetime import datetime, timedelta, timezone
from backup_retention import to_delete

NOW = datetime(2026, 12, 2, 12, tzinfo=timezone.utc)


def entry(days_ago, hour=0, tag=''):
    when = NOW - timedelta(days=days_ago) + timedelta(hours=hour)
    return (f'a{days_ago}-{hour}{tag}', when.isoformat())


class RetentionTests(unittest.TestCase):
    def test_empty(self):
        self.assertEqual(to_delete([]), [])

    def test_keeps_newest_of_each_day(self):
        items = [entry(0, h) for h in range(5)]
        self.assertEqual(len(to_delete(items)), 4)
        self.assertNotIn('a0-4', to_delete(items))

    def test_latest_is_never_deleted(self):
        items = [entry(d) for d in range(0, 200)]
        self.assertNotIn('a0-0', to_delete(items))

    def test_bounded_over_a_year(self):
        items = [entry(d) for d in range(0, 365)]
        kept = len(items) - len(to_delete(items))
        self.assertLessEqual(kept, 7 + 4 + 3)
        self.assertGreaterEqual(kept, 7 + 3)

    def test_old_monthly_survives(self):
        items = [entry(d) for d in range(0, 30)] + [entry(45), entry(46)]
        gone = to_delete(items)
        self.assertNotIn('a45-0', gone)  # la plus récente du mois est gardée
        self.assertIn('a46-0', gone)

    def test_naive_and_z_timestamps(self):
        self.assertEqual(to_delete([('x', '2026-12-02T10:00:00'), ('y', '2026-12-02T09:00:00Z')]), ['y'])

    def test_bad_stamp_raises(self):
        with self.assertRaises(ValueError):
            to_delete([('x', 'pas une date')])


if __name__ == '__main__':
    unittest.main()
