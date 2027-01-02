"""Dernier test sur la base jetable de CI, sans clé ni appel à Stripe."""
from concurrent.futures import ThreadPoolExecutor
from decimal import Decimal
import os
from threading import Barrier
import unittest
from uuid import UUID, uuid4

from test_waitlist_concurrency import as_admin, query


class CardCheckoutTests(unittest.TestCase):
    def simultaneous(self, left, right, expression):
        start = Barrier(2)

        def invoke(actor):
            start.wait(timeout=5)
            # La transaction gagnante reste ouverte le temps du second appel.
            sql = f"""
              select extract(epoch from clock_timestamp());
              select {expression};
              select pg_sleep(0.7);
              select extract(epoch from clock_timestamp());
            """
            result = as_admin(str(actor), sql) if actor is not None else self.server(sql)
            before, value, after = result.split()
            return Decimal(before), value, Decimal(after)

        with ThreadPoolExecutor(max_workers=2) as pool:
            first, second = pool.map(invoke, [left, right])
        self.assertLess(max(first[0], second[0]), min(first[2], second[2]),
                        "Les deux sessions doivent se chevaucher")
        return first[1], second[1]

    @staticmethod
    def server(sql):
        return query("""
            begin;
            set local role service_role;
            set local request.jwt.claims = '{"role":"service_role"}';
        """ + sql + " commit;")

    def test_two_administrators_share_one_checkout(self):
        # Comme le reste du banc, query() cible uniquement la pile locale
        # jetable de CI. La tâche suivante la détruit sans la sauvegarder.
        if os.environ.get("GITHUB_ACTIONS") != "true":
            self.fail("Ce scénario est réservé à la base jetable de GitHub Actions.")
        club = UUID(query("select (public.create_club('Club Session Carte','CSC')).id;"))
        a, b = uuid4(), uuid4()
        query(f"""
          begin;
          update private.invoice_settings
          set seller_name='Éditeur fictif', seller_address='1 rue Test, Paris',
              siret='12345678900012', contact_email='test@example.invalid';
          insert into auth.users(id,email,raw_user_meta_data,raw_app_meta_data)
          select id, id::text || '@example.invalid',
                 jsonb_build_object('first_name','Admin','last_name',nom),
                 jsonb_build_object('club_id','{club}'::text)
          from (values ('{a}'::uuid,'Un'), ('{b}'::uuid,'Deux')) as admins(id,nom);
          update public.profiles set role='admin', status='active'
          where id in ('{a}','{b}');
          commit;
        """)
        as_admin(str(a), """select public.admin_set_club_contact('Camille Dupont', null, null,
                 '12 rue du Stade, 31650 Auzielle', null, null);""")
        checkout, other = self.simultaneous(
            a, b, "public.admin_prepare_card_payment()->>'checkout_id'")
        self.assertEqual(UUID(checkout), UUID(other))
        self.assertEqual(query(f"select count(*) from private.card_checkouts "
                               f"where club_id='{club}' and status='pending';"), "1")
        self.assertEqual(query(f"select count(*) from public.club_payments "
                               f"where club_id='{club}';"), "0")

        # Deux livraisons concurrentes du même paiement, puis du même remboursement.
        recorded = self.simultaneous(
            None, None, f"public.stripe_record_card_payment('{UUID(checkout)}', "
                        "'cs_concurrent', 7900, 'eur')->>'already_recorded'")
        self.assertCountEqual(recorded, ["false", "true"])
        self.assertEqual(query(f"select count(*) from public.club_payments "
                               f"where club_id='{club}';"), "1")
        self.assertEqual(query(f"select count(*) from public.club_invoices "
                               f"where club_id='{club}' and status='issued';"), "1")
        self.server("select public.stripe_attach_card_details("
                    "'cs_concurrent', 'pi_concurrent', 125, null);")
        refunded = self.simultaneous(
            None, None, "public.stripe_record_refund('pi_concurrent', 're_concurrent', "
                        "2000, 'Partiel')->>'already_recorded'")
        self.assertCountEqual(refunded, ["false", "true"])
        self.assertEqual(query(f"select refunded_cents from public.club_payments "
                               f"where club_id='{club}';"), "2000")
        self.assertEqual(query(f"select count(credit_note_number) from private.club_refunds "
                               f"where club_id='{club}';"), "1")


if __name__ == "__main__":
    unittest.main(verbosity=2)
