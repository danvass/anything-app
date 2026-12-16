"""Executable examples for the plan. Synthetic, in memory, no network."""
import sqlite3
import unittest


class DataContract(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.executescript("""
            PRAGMA foreign_keys=ON;
            CREATE TABLE item(id TEXT PRIMARY KEY, scope TEXT, title TEXT,
                              UNIQUE(id,scope));
            CREATE TABLE pending(op TEXT PRIMARY KEY, item TEXT,
                                 scope TEXT NOT NULL CHECK(scope='us'),
                                 FOREIGN KEY(item,scope) REFERENCES item(id,scope));
            CREATE TABLE layout(phone TEXT PRIMARY KEY, view TEXT);
            INSERT INTO layout VALUES ('A','cards'),('B','list');
            INSERT INTO item VALUES ('i1','us','Dinner'),('p','local','Flight');
        """)

    def test_undo_preserves_content_and_partner_layout(self):
        self.db.execute("UPDATE layout SET view='travel' WHERE phone='A'")
        self.db.execute("UPDATE item SET title='Concert' WHERE id='i1'")
        self.db.execute("UPDATE layout SET view='cards' WHERE phone='A'")
        self.assertEqual(self.db.execute("SELECT * FROM layout ORDER BY phone").fetchall(),
                         [('A', 'cards'), ('B', 'list')])
        self.assertEqual(self.db.execute("SELECT title FROM item WHERE id='i1'").fetchone(),
                         ('Concert',))

    def test_private_record_rejected_even_if_mislabelled(self):
        for scope in ('local', 'us'):
            with self.assertRaises(sqlite3.IntegrityError), self.db:
                self.db.execute("INSERT INTO pending VALUES ('op','p',?)", (scope,))

    def test_failed_enqueue_rolls_back_edit(self):
        with self.assertRaises(sqlite3.IntegrityError), self.db:
            self.db.execute("INSERT INTO item VALUES ('i2','us','Walk')")
            self.db.execute("INSERT INTO pending VALUES ('op','missing','us')")
        self.assertFalse(self.db.execute("SELECT * FROM item WHERE id='i2'").fetchall())

    def test_repeated_mutation_is_idempotent(self):
        for _ in range(2):
            self.db.execute("""INSERT INTO pending VALUES ('op','i1','us')
                               ON CONFLICT(op) DO NOTHING""")
        self.assertEqual(self.db.execute("SELECT count(*) FROM pending").fetchone(), (1,))

    def test_snapshot_survives_additive_change(self):
        backup = sqlite3.connect(':memory:')
        self.addCleanup(backup.close)
        self.db.backup(backup)
        self.db.execute("ALTER TABLE item ADD COLUMN rating INTEGER")
        self.assertEqual(self.db.execute("SELECT rating FROM item WHERE id='i1'").fetchone(),
                         (None,))
        self.assertEqual(backup.execute("PRAGMA integrity_check").fetchone(), ('ok',))
        self.assertEqual(backup.execute("SELECT * FROM item ORDER BY id").fetchall(),
                         self.db.execute("SELECT id,scope,title FROM item ORDER BY id").fetchall())


if __name__ == '__main__':
    unittest.main(verbosity=2)
