"""SQLite reference test for runtime-defined fields. No native app required."""
import json
import sqlite3
import unittest


class DynamicData(unittest.TestCase):
    def test_new_game_and_optional_task_field_without_ddl(self):
        db = sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        db.executescript("""
            CREATE TABLE field(collection TEXT, id TEXT, kind TEXT,
                               PRIMARY KEY(collection, id));
            CREATE TABLE item(id TEXT PRIMARY KEY, collection TEXT, payload TEXT);
            INSERT INTO field VALUES ('tasks','f1','text');
            INSERT INTO item VALUES ('t1','tasks','{"f1":"Renew insurance"}');
        """)
        schema = db.execute("PRAGMA schema_version").fetchone()
        db.executemany("INSERT INTO field VALUES(?,?,?)", [
            ('tasks', 'f2', 'date'), ('game', 'f3', 'integer'),
            ('game', 'f4', 'list')])
        types = {'integer': int, 'list': list, 'text': str, 'date': str}

        def insert_game(turn):
            spec = dict(db.execute("SELECT id,kind FROM field WHERE collection='game'"))
            payload = {'f3': turn, 'f4': [8, 3, 7]}
            for key, value in payload.items():
                if type(value) is not types[spec[key]]:
                    raise ValueError(key)
            db.execute("INSERT INTO item VALUES ('g1','game',?)", (json.dumps(payload),))

        with self.assertRaises(ValueError):
            insert_game("one")
        insert_game(1)
        rows = {key: json.loads(value) for key, value in db.execute("SELECT id,payload FROM item")}
        self.assertEqual(rows['g1']['f4'], [8, 3, 7])
        self.assertEqual(rows['t1']['f1'], 'Renew insurance')
        self.assertIsNone(rows['t1'].get('f2'))
        self.assertEqual(schema, db.execute("PRAGMA schema_version").fetchone())


if __name__ == '__main__':
    unittest.main(verbosity=2)
