"""#2160: a function that grew is listed with its length and branches before and now, and the busiest file."""
import subprocess
import tempfile
import unittest
from pathlib import Path

from harness import growth


class GrowthTests(unittest.TestCase):
    def test_a_grown_function_and_a_busy_file_are_listed(self):
        with tempfile.TemporaryDirectory() as temp:
            repo = Path(temp)
            def commit(text):
                (repo/'a.gd').write_text(text, encoding='utf-8')
                for args in (['add', '.'], ['-c', 'user.name=t', '-c', 'user.email=t@example.invalid', '-c', 'commit.gpgsign=false', 'commit', '-qm', 'x']):
                    subprocess.run(['git', *args], cwd=repo, check=True)
            subprocess.run(['git', 'init', '-q'], cwd=repo, check=True)
            commit('func still():\n\tpass\n\nfunc grows(x):\n\tpass\n')
            commit('func still():\n\tpass\n\nfunc grows(x):\n\tif x and x>1: # or not\n\t\tprint("if")\n')
            page = growth.report(repo, 'HEAD~1')
        self.assertIn('| `a.gd` `grows` | 2, 3 | 0, 2 |', page)
        self.assertNotIn('`still`', page)
        self.assertIn('| `a.gd` | 1 | 0 |', page)


if __name__ == '__main__':
    unittest.main()
