"""Plusieurs joueurs répondent au même moment, avec de vraies sessions.

Base locale jetable uniquement : aucune adresse ni identité réelle.
"""

from concurrent.futures import ThreadPoolExecutor
import json
import threading
import unittest
import uuid

from test_waitlist_concurrency import query


PLAYERS = 12
SEASON = "a2610000-0000-4000-8000-000000000001"
OPPONENT = "a2630000-0000-4000-8000-000000000001"


def profile_id(i):
    return f"a2600000-0000-4000-8000-{i:012d}"


def player_id(i):
    return f"a2620000-0000-4000-8000-{i:012d}"


def as_member(i, sql):
    claims = json.dumps({"sub": profile_id(i), "role": "authenticated"})
    return query(f"begin; set local role authenticated; "
                 f"set local request.jwt.claims = '{claims}'; {sql} commit;")


class AvailabilityConcurrencyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.club = query("select (public.create_club('Concurrent Presence', 'CPR')).id;")
        uuid.UUID(cls.club)
        cls.addClassCleanup(cls.cleanup)
        users = ",".join(
            f"('{profile_id(i)}','presence-{i}@example.invalid',"
            f"'{{\"first_name\":\"Joueur{chr(65 + i)}\"}}'::jsonb,"
            f"'{{\"club_id\":\"{cls.club}\"}}'::jsonb)" for i in range(PLAYERS))
        players = ",".join(
            f"('{player_id(i)}','{SEASON}','Joueur{chr(65 + i)}','Test',true,{i + 1},"
            f"'{profile_id(i)}')" for i in range(PLAYERS))
        query(f"""
          begin;
          insert into auth.users(id,email,raw_user_meta_data,raw_app_meta_data)
          values {users};
          update public.profiles set status='active',
            role=case when id='{profile_id(0)}' then 'admin' else role end
          where club_id='{cls.club}';
          set local app.club_id = '{cls.club}';
          insert into public.seasons(id,name,status) values ('{SEASON}','2089-2090','open');
          insert into public.opponents(id,name) values ('{OPPONENT}','Presence FC');
          insert into public.season_players(
            id,season_id,first_name,last_name,is_active,position,profile_id
          ) values {players};
          commit;
        """)
        # Le vrai chemin de l'appli : l'administrateur crée deux matchs.
        cls.matches = [as_member(0, f"""
          select public.admin_create_match_complete_v3(
            '{SEASON}','{OPPONENT}',
            (now() at time zone 'Europe/Paris')::date + {day},
            '21:00'::time,'domicile',2.0,3.0,4.0,6);""") for day in (2, 3)]
        for match in cls.matches:
            uuid.UUID(match)

    @classmethod
    def cleanup(cls):
        query(f"""
          begin;
          set local app.club_id = '{cls.club}';
          delete from private.sport_admin_audit_log where club_id='{cls.club}';
          delete from public.match_sport_participants where club_id='{cls.club}';
          delete from public.matches where club_id='{cls.club}';
          delete from public.clubs where id='{cls.club}';
          delete from auth.users where email like 'presence-%@example.invalid';
          commit;
        """)

    def together(self, operations):
        barrier = threading.Barrier(len(operations))

        def run(operation):
            barrier.wait(timeout=10)
            return as_member(*operation)

        with ThreadPoolExecutor(max_workers=len(operations)) as pool:
            # Chaque résultat est lu : un blocage mutuel fait échouer le test.
            list(pool.map(run, operations))

    def answers(self, match):
        return query(f"select string_agg(distinct availability_status::text, ',') "
                     f"from public.match_sport_participants where match_id='{match}' "
                     f"and season_player_id is not null;")

    def answer(self, i, match, status):
        return (i, f"select public.set_my_match_availability('{match}','{status}',null);")

    def test_whole_team_answers_together(self):
        for status in ("available", "absent", "available"):
            self.together([self.answer(i, self.matches[0], status) for i in range(PLAYERS)])
            self.assertEqual(self.answers(self.matches[0]), status)
        self.assertEqual(int(query(
            f"select count(*) from public.match_sport_participants "
            f"where match_id='{self.matches[0]}' and convocation_status='convoked';")), 6)

    def test_answers_mixed_with_admin_actions(self):
        for status in ("available", "absent"):
            other = "absent" if status == "available" else "available"
            self.together(
                [self.answer(i, self.matches[i % 2], status) for i in range(1, 7)]
                + [(0, f"select public.admin_override_match_availability("
                       f"'{self.matches[0]}','{player_id(8)}','{other}',null,'test');"),
                   (0, f"select public.admin_get_match_convocations("
                       f"'{self.matches[1]}');"),
                   (0, "select public.admin_set_waitlist_manual_count("
                       f"'{player_id(10)}',{1 if status == 'available' else 2});"),
                   (9, "select public.cancel_my_unavailability((public.set_my_unavailability("
                       "null,(now() at time zone 'Europe/Paris')::date,"
                       "(now() at time zone 'Europe/Paris')::date + 10,'test'"
                       ")->>'id')::uuid);")])
            self.assertEqual(int(query(
                f"select count(*) from public.match_sport_participants "
                f"where availability_status='{status}' and (match_id,season_player_id) in "
                f"({','.join(f'''('{self.matches[i % 2]}','{player_id(i)}')''' for i in range(1, 7))});")), 6)


if __name__ == "__main__":
    unittest.main(verbosity=2)
