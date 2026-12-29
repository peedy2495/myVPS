"""Private SMTP config rendering must preserve credentials without config injection."""
import importlib.machinery
import importlib.util
from pathlib import Path
import sys
import unittest

sys.dont_write_bytecode = True
path = Path(__file__).resolve().parents[1] / 'rootfs/usr/local/sbin/vps-write-mail-config'
loader = importlib.machinery.SourceFileLoader('mail_config', str(path))
spec = importlib.util.spec_from_loader(loader.name, loader)
module = importlib.util.module_from_spec(spec)
loader.exec_module(module)


class ConfigTests(unittest.TestCase):
    def test_native_quoted_password(self):
        value = module.render('account default\n', 'p"ass\\word with spaces')
        self.assertEqual(value, 'account default\npassword "p\\"ass\\\\word with spaces"\n')

    def test_empty_and_multiline_passwords_are_rejected(self):
        for value in ('', 'first\naccount evil', 'first\rsecond', 'null\x00'):
            with self.subTest(value=value), self.assertRaises(ValueError):
                module.render('account default', value)


if __name__ == '__main__':
    unittest.main()
