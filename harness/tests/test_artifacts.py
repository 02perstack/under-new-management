from pathlib import Path
import tempfile
import unittest
import zipfile
from harness.artifacts import files,inspect_build,package_directory,verify_zip


class ArtifactTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.payload=self.root/'payload'; self.payload.mkdir()
        (self.payload/'game.pck').write_bytes(b'actual fixture bytes')

    def test_package_extracts_and_hashes_all_members(self):
        report=package_directory(self.payload,self.root/'game.zip')
        self.assertTrue(report['extraction_verified'])
        self.assertTrue(verify_zip(self.root/'game.zip',files(self.payload)))

    def test_rejects_changed_content(self):
        package_directory(self.payload,self.root/'game.zip')
        (self.payload/'game.pck').write_bytes(b'changed')
        with self.assertRaises(ValueError): verify_zip(self.root/'game.zip',files(self.payload))

    def test_rejects_path_escape(self):
        archive=self.root/'unsafe.zip'
        with zipfile.ZipFile(archive,'w') as z: z.writestr('../outside','bad')
        with self.assertRaisesRegex(ValueError,'Unsafe'): verify_zip(archive,{})

    def test_rejects_duplicate_members(self):
        archive=self.root/'duplicate.zip'
        with zipfile.ZipFile(archive,'w') as z:
            z.writestr('same','one')
            import warnings
            with warnings.catch_warnings():
                warnings.simplefilter('ignore'); z.writestr('same','two')
        with self.assertRaisesRegex(ValueError,'Duplicate'): verify_zip(archive,{})

    def test_rejects_archive_inside_payload(self):
        with self.assertRaises(ValueError): package_directory(self.payload,self.payload/'recursive.zip')

    def test_missing_export_assets_fail_closed(self):
        report=inspect_build(self.root/'windows',self.root/'web',self.root/'harness/evidence/check',self.root)
        self.assertFalse(report['passed']); self.assertFalse(report['release_verified'])
        self.assertFalse(report['source_provenance_verified'])


if __name__=='__main__': unittest.main()
