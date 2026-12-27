"""Offline tests for the IPA selected for upload."""
import hashlib
import plistlib
import tempfile
import unittest
import zipfile
from pathlib import Path

from verify_ios_export import verify


class ExportTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.options = {'method': 'app-store-connect'}
        self.ipa = self.folder / 'CraneExam.ipa'
        with zipfile.ZipFile(self.ipa, 'w') as f:
            f.writestr('Payload/CraneExam.app/Info.plist', plistlib.dumps({
                'CFBundleIdentifier': 'com.safa.crane',
                'CFBundleShortVersionString': '1.2.3',
                'CFBundleVersion': '41',
            }, fmt=plistlib.FMT_BINARY))
            f.writestr('Payload/CraneExam.app/Frameworks/X.framework/Info.plist', b'ignored')

    def check(self, preview='false', bundle='com.safa.crane', version='1.2.3', build='41'):
        return verify(self.folder, self.options, preview, bundle, version, build)

    def test_shared(self):
        path, sha = self.check()
        self.assertEqual(path, self.ipa)
        self.assertEqual(sha, hashlib.sha256(self.ipa.read_bytes()).hexdigest())

    def test_preview_must_be_internal(self):
        with self.assertRaises(ValueError):
            self.check(preview='true')
        self.options['testFlightInternalTestingOnly'] = True
        self.assertEqual(self.check(preview='true')[0], self.ipa)
        with self.assertRaises(ValueError):
            self.check()

    def test_wrong_mode_or_metadata(self):
        for args in [{'bundle': 'other'}, {'version': '1.1.0'}, {'build': '42'}, {'preview': ''}]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                self.check(**args)
        self.options['method'] = 'development'
        with self.assertRaises(ValueError):
            self.check()

    def test_ambiguous_export(self):
        (self.folder / 'duplicate.ipa').write_bytes(self.ipa.read_bytes())
        with self.assertRaises(ValueError):
            self.check()
        with tempfile.TemporaryDirectory() as empty, self.assertRaises(ValueError):
            verify(Path(empty), self.options, 'false', 'com.safa.crane', '1.2.3', '41')


if __name__ == '__main__':
    unittest.main()
