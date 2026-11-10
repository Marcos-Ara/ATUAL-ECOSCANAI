import unittest

from tool.export_supabase_dataset import sample_file_stem
from tool.supabase_url import validate_supabase_url


class ExportDatasetPrivacyTest(unittest.TestCase):
    def test_sample_filename_is_not_based_on_account_identifiers(self):
        self.assertEqual(sample_file_stem(0), "sample_000000")
        self.assertEqual(sample_file_stem(42), "sample_000042")

    def test_negative_sample_index_is_rejected(self):
        with self.assertRaises(ValueError):
            sample_file_stem(-1)

    def test_only_the_configured_ecoscan_supabase_host_is_accepted(self):
        self.assertEqual(
            validate_supabase_url("https://kekcfxoiyufskltnzlie.supabase.co/"),
            "https://kekcfxoiyufskltnzlie.supabase.co",
        )
        for url in (
            "https://attacker.supabase.co",
            "https://kekcfxoiyufskltnzlie.supabase.co.attacker.test",
            "https://user@kekcfxoiyufskltnzlie.supabase.co",
            "https://kekcfxoiyufskltnzlie.supabase.co/other-project",
            "http://kekcfxoiyufskltnzlie.supabase.co",
        ):
            with self.subTest(url=url), self.assertRaises(ValueError):
                validate_supabase_url(url)


if __name__ == "__main__":
    unittest.main()
