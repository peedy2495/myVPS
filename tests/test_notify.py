"""Restart notification behaviour; SMTP and needrestart are mocked."""
import importlib.machinery
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
SCRIPT = Path(__file__).resolve().parents[1] / 'rootfs/usr/local/sbin/vps-restart-notify'
loader = importlib.machinery.SourceFileLoader('notify', str(SCRIPT))
spec = importlib.util.spec_from_loader(loader.name, loader)
notify = importlib.util.module_from_spec(spec)
loader.exec_module(notify)


class PendingTests(unittest.TestCase):
    def test_current_and_unknown_microcode_do_not_alert(self):
        self.assertFalse(notify.pending('NEEDRESTART-KSTA: 1\nNEEDRESTART-UCSTA: 0\n'))
        self.assertFalse(notify.pending('NEEDRESTART-KSTA: 1\nNEEDRESTART-UCSTA: 1\n'))

    def test_outdated_kernel_microcode_services_and_marker_alert(self):
        for report in ('NEEDRESTART-KSTA: 2\n', 'NEEDRESTART-KSTA: 3\n',
                       'NEEDRESTART-UCSTA: 2\n', 'NEEDRESTART-SVC: ssh.service\n',
                       'NEEDRESTART-SESS: sysadmin @ session #1\n',
                       'NEEDRESTART-CONT: container\n'):
            with self.subTest(report=report):
                self.assertTrue(notify.pending(report))
        self.assertTrue(notify.pending('', reboot_marker=True))


class DeliveryTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.root = Path(self.directory.name)
        secret = self.root / 'etc/msmtp/zoho-password'
        secret.parent.mkdir(parents=True)
        secret.write_text('fixture-only')
        (self.root / 'var/lib').mkdir(parents=True)
        self.paths = patch.object(notify, 'Path', side_effect=lambda path: self.root / path.lstrip('/'))
        self.uid = patch.object(notify.os, 'geteuid', return_value=0)
        self.paths.start()
        self.uid.start()
        self.report = 'NEEDRESTART-KSTA: 3\n'
        self.deliveries = 0
        self.fail_smtp = False
        self.processes = patch.object(notify.subprocess, 'run', side_effect=self.run_command)
        self.processes.start()

    def tearDown(self):
        self.processes.stop()
        self.uid.stop()
        self.paths.stop()
        self.directory.cleanup()

    def run_command(self, command, **kwargs):
        if command == ['/usr/sbin/needrestart', '-b']:
            self.assertTrue(kwargs['check'])
            return subprocess.CompletedProcess(command, 0, stdout=self.report)
        self.assertEqual(command, ['/usr/bin/msmtp', '-t'])
        self.assertIn('peter@butzies.de', kwargs['input'])
        if self.fail_smtp:
            raise subprocess.CalledProcessError(75, command)
        self.deliveries += 1
        return subprocess.CompletedProcess(command, 0)

    def test_daily_dedup_changed_status_and_recovery(self):
        self.assertEqual(notify.main(), 0)
        self.assertEqual(notify.main(), 0)
        self.assertEqual(self.deliveries, 1)
        self.report += 'NEEDRESTART-SVC: ssh.service\n'
        self.assertEqual(notify.main(), 0)
        self.assertEqual(self.deliveries, 2)
        self.report = 'NEEDRESTART-KSTA: 1\n'
        self.assertEqual(notify.main(), 0)
        self.assertFalse((self.root / 'var/lib/vps-restart-notify/state.json').exists())
        self.report = 'NEEDRESTART-KSTA: 3\n'
        self.assertEqual(notify.main(), 0)
        self.assertEqual(self.deliveries, 3)

    def test_failed_delivery_does_not_mark_notification_sent(self):
        self.fail_smtp = True
        with self.assertRaises(subprocess.CalledProcessError):
            notify.main()
        self.assertFalse((self.root / 'var/lib/vps-restart-notify/state.json').exists())
        self.fail_smtp = False
        self.assertEqual(notify.main(), 0)
        self.assertEqual(self.deliveries, 1)


if __name__ == '__main__':
    unittest.main()
