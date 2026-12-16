import tempfile
import unittest
import zipfile
from pathlib import Path

from harness import package_versions, release


def make_zip(path, members):
    with zipfile.ZipFile(path, 'w') as z:
        for name, text in members.items(): z.writestr(name, text)
    return path


def packages(folder, version, stale=None):
    """Three candidate zips that name version in every player document; stale names a (kind, doc) to get wrong."""
    def docs(kind):
        return {d: f'Release notes for {"build1-dev" if stale == (kind, d) else version}.\n' for d in release.VERSION_DOCS}
    source = {f'UnderNewManagement-Build1/{d}': t for d, t in docs('Source').items()}
    source['UnderNewManagement-Build1/project.godot'] = f'config/version="{version}"\n'
    archives = {'Source': make_zip(folder / 'source.zip', source)}
    for kind in ('Windows', 'Web'):
        members = {f'{kind.lower()}/{d}': t for d, t in docs(kind).items()}
        members[f'{kind.lower()}/game.pck'] = 'binary'
        archives[kind] = make_zip(folder / f'{kind}.zip', members)
    return archives


class PackageVersionTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.folder = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_matching_packages_return_the_version(self):
        self.assertEqual(package_versions.check_packages(packages(self.folder, 'build20-dev')), 'build20-dev')

    def test_a_stale_player_document_is_named(self):
        archives = packages(self.folder, '1.0.0', stale=('Web', 'docs/KNOWN_LIMITATIONS.md'))
        with self.assertRaisesRegex(ValueError, r'Web: docs/KNOWN_LIMITATIONS\.md does not name 1\.0\.0'):
            package_versions.check_packages(archives)

    def test_a_longer_version_does_not_count_as_a_match(self):
        archives = packages(self.folder, '1.0.0')
        make_zip(archives['Windows'], {f'windows/{d}': 'Release notes for 1.0.01.\n' for d in release.VERSION_DOCS})
        with self.assertRaisesRegex(ValueError, 'Windows: docs/RELEASE_NOTES\\.md does not name 1\\.0\\.0'):
            package_versions.check_packages(archives)

    def test_a_missing_package_is_refused(self):
        archives = packages(self.folder, '1.0.0')
        del archives['Web']
        with self.assertRaisesRegex(ValueError, 'Missing package: Web'):
            package_versions.check_packages(archives)

    def test_a_source_without_a_version_is_refused(self):
        archives = packages(self.folder, '1.0.0')
        make_zip(archives['Source'], {'UnderNewManagement-Build1/project.godot': 'config_version=5\n'})
        with self.assertRaisesRegex(ValueError, 'no config/version'):
            package_versions.check_packages(archives)

    def test_cli_exit_codes(self):
        good = packages(self.folder, '1.0.0')
        args = ['--source', str(good['Source']), '--windows', str(good['Windows']), '--web', str(good['Web'])]
        self.assertEqual(package_versions.main(args), 0)
        bad = packages(self.folder, '1.0.0', stale=('Windows', 'docs/SUPPORT_GUIDE.md'))
        args = ['--source', str(bad['Source']), '--windows', str(bad['Windows']), '--web', str(bad['Web'])]
        self.assertEqual(package_versions.main(args), 1)


if __name__ == '__main__':
    unittest.main()
