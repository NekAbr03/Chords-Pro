import unittest

from url_policy import is_supported_url


class UrlPolicyTest(unittest.TestCase):
    def test_allows_supported_https_hosts(self):
        self.assertTrue(is_supported_url("https://tabs.ultimate-guitar.com/tab/x"))
        self.assertTrue(is_supported_url("https://www.ultimate-guitar.com/search.php?q=x"))
        self.assertTrue(is_supported_url("https://mychords.net/ru/foo"))
        self.assertTrue(is_supported_url("https://mychords.net"))

    def test_rejects_suffix_bypass(self):
        self.assertFalse(is_supported_url("https://mychords.net.evil.com/x"))
        self.assertFalse(is_supported_url("https://evil-mychords.net/x"))
        self.assertFalse(is_supported_url("https://ultimate-guitar.com.evil.com/x"))

    def test_rejects_other_schemes_and_hosts(self):
        self.assertFalse(is_supported_url("http://mychords.net/x"))
        self.assertFalse(is_supported_url("file:///etc/passwd"))
        self.assertFalse(is_supported_url("https://127.0.0.1/x"))
        self.assertFalse(is_supported_url(""))
        self.assertFalse(is_supported_url("not a url"))


if __name__ == "__main__":
    unittest.main()
