import unittest

from harness import issue_status as s


class IssueStatusTest(unittest.TestCase):
    def test_classify(self):
        closed = [{"number": 2, "state": "CLOSED"}]
        self.assertEqual(s.classify([], []), "status:to-build")
        self.assertEqual(s.classify([], closed), "status:ready-to-close")
        self.assertEqual(s.classify(["awaiting-human-check"], closed), "status:waiting-person")
        self.assertEqual(s.classify(["status:waiting-person", "v2-deferred"], []), "status:deferred")

    def test_catalogued_methods_prevent_false_readiness(self):
        body = (
            "## Method catalogue\r\n"
            "| Issue | Method | Status |\r\n"
            "|---|---|---|\r\n"
            "| #885 | Pareto chart | Catalogued, not started |\r\n"
            "| #890 | Factorial test | Closed |\r\n"
            "| #891 | Queue model | Catalogued, not started |\r\n"
            "A note mentioning Catalogued, not started."
        )
        n = s.catalogued_methods(body)
        self.assertEqual(n, 2)
        self.assertEqual(s.catalogued_methods(None), 0)
        closed = [{"number": 890, "state": "CLOSED"}]
        self.assertEqual(s.classify([], closed, catalogued=n), "status:to-build")
        self.assertEqual(s.classify(["status:deferred"], closed, catalogued=n), "status:deferred")
        self.assertIn("outside the linked sub-issue count): 2", s.comment("status:to-build", closed, [], [], n))

    def test_open_requirements_prevent_false_readiness(self):
        closed = [{"number": 2, "state": "CLOSED"}]
        rows = [{"id": "ACC-1", "status": "implemented"}, {"id": "ACC-2", "status": "open"}]
        self.assertEqual(s.classify([], closed, rows), "status:to-build")
        self.assertEqual(s.classify([], closed, rows[:1]), "status:ready-to-close")
        self.assertEqual(s.classify(["status:waiting-person"], closed, rows), "status:waiting-person")

    def test_links_and_rows(self):
        links = s.pr_links([{"number": 9, "title": "x", "body": "Part of #1, #2 and #3. See #4."}])
        self.assertEqual(sorted(links), [1, 2, 3])
        rows = [{"owner": "#45", "description": ""}, {"owner": "x", "description": "(#4)"}]
        self.assertEqual(s.rows_for(4, rows), rows[1:])


if __name__ == "__main__":
    unittest.main()
