import unittest
from build_version import next_version


class VersionTests(unittest.TestCase):
    def test_new_series(self):
        refs = ["refs/tags/ios/v1.1.12", "refs/tags/v1.1.12+202610090739"]
        self.assertEqual(next_version("1.2.1", refs), "1.2.1")
        self.assertEqual(next_version("1.2.1", refs + ["refs/tags/ios/v1.2.1"]), "1.2.2")

    def test_patch(self):
        refs = ["abc\trefs/tags/v1.0.16+202610090721", "refs/tags/v1.1.7-rc"]
        self.assertEqual(next_version("1.1.1", refs), "1.1.1")
        refs += ["refs/tags/ios/v1.1.1", "refs/tags/v1.1.1+202610090722"]
        self.assertEqual(next_version("1.1.1", refs), "1.1.2")
        self.assertEqual(next_version("1.1.1", refs + ["refs/tags/ios/v1.1.2"]), "1.1.3")
        self.assertEqual(next_version("1.1.1", refs + ["refs/tags/ios/v1.1.9"]), "1.1.10")
        self.assertEqual(next_version("1.2.0", refs), "1.2.0")


if __name__ == "__main__":
    unittest.main()
