import unittest

from harness import issue_status as s


class IssueStatusTest(unittest.TestCase):
    def test_classify(self):
        closed = [{"number": 2, "state": "CLOSED"}]
        self.assertEqual(s.classify([], []), "status:to-build")
        self.assertEqual(s.classify([], closed), "status:ready-to-close")
        self.assertEqual(s.classify(["awaiting-human-check"], closed), "status:waiting-person")
        self.assertEqual(s.classify(["status:waiting-person", "v2-deferred"], []), "status:deferred")

    def test_links_and_rows(self):
        links = s.pr_links([{"number": 9, "title": "x", "body": "Part of #1, #2 and #3. See #4."}])
        self.assertEqual(sorted(links), [1, 2, 3])
        rows = [{"owner": "#45", "description": ""}, {"owner": "x", "description": "(#4)"}]
        self.assertEqual(s.rows_for(4, rows), rows[1:])


if __name__ == "__main__":
    unittest.main()
