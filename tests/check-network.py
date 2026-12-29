#!/usr/bin/env python3
"""Exercise ingress rules, SSH and su in a disposable container, without host ports."""
import argparse
import json
from pathlib import Path
import secrets
import subprocess
import tempfile
import time


def run(*arguments, **kwargs):
    return subprocess.run(arguments, check=True, capture_output=True, **kwargs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--image', default='myvps-check:local')
    args = parser.parse_args()
    name = 'myvps-test-' + secrets.token_hex(4)
    fixture = (
        'import http.server,threading; '
        'servers=[http.server.ThreadingHTTPServer(("0.0.0.0",p),'
        'http.server.SimpleHTTPRequestHandler) for p in (8080,8443)]; '
        'threading.Thread(target=servers[0].serve_forever,daemon=True).start(); '
        'servers[1].serve_forever()'
    )
    command = ('bash /src/scripts/configure-target.sh >/tmp/configure.log 2>&1 && '
               'nft -f /etc/nftables.conf && /usr/sbin/sshd && exec python3 -c "$1"')
    run('docker', 'run', '--detach', '--name', name, '--cap-add', 'NET_ADMIN',
        args.image, 'bash', '-c', command, 'fixture', fixture)
    try:
        info = json.loads(run('docker', 'inspect', name).stdout)[0]
        address = info['NetworkSettings']['Networks']['bridge']['IPAddress']

        def request(port):
            return subprocess.run(
                ['curl', '--noproxy', '*', '--silent', '--max-time', '2', '--output',
                 '/dev/null', '--write-out', '%{http_code}', f'http://{address}:{port}/'],
                capture_output=True, text=True)

        for _ in range(20):
            response = request(80)
            if response.returncode == 0:
                break
            time.sleep(0.25)
        assert response.returncode == 0 and response.stdout == '200', response
        response = request(443)  # Plain HTTP fixture tests the TCP redirect only.
        assert response.returncode == 0 and response.stdout == '200', response
        print('PASS: external 80/443 reach internal 8080/8443')
        for port in (22, 8080, 8443):
            assert request(port).returncode != 0, f'Unexpected open port: {port}'
        print('PASS: external 22/8080/8443 blocked')
        with tempfile.TemporaryDirectory(prefix='myvps-ssh-') as temporary:
            key = Path(temporary) / 'fixture'
            run('ssh-keygen', '-q', '-t', 'ed25519', '-N', '', '-f', str(key))
            run('docker', 'exec', '--interactive', name, 'bash', '-c',
                'cat >> /home/sysadmin/.ssh/authorized_keys', input=key.with_suffix('.pub').read_bytes())
            ssh = ['ssh', '-o', 'StrictHostKeyChecking=no', '-o', 'UserKnownHostsFile=/dev/null',
                   '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=3', '-o', 'IdentitiesOnly=yes',
                   '-i', str(key), '-p', '22822']
            result = run(*ssh, f'sysadmin@{address}', 'id', '-un', text=True)
            assert result.stdout.strip() == 'sysadmin'
            for login, extra in [('root', []), ('sysadmin', ['-o', 'PreferredAuthentications=password'])]:
                denied = subprocess.run(ssh + extra + [f'{login}@{address}', 'true'],
                                        capture_output=True, text=True)
                assert denied.returncode != 0 and 'Permission denied' in denied.stderr, denied
        print('PASS: sysadmin key login on 22822; root and password SSH rejected')
        password = secrets.token_urlsafe(24)
        run('docker', 'exec', '--interactive', name, 'chpasswd', input=f'root:{password}\n'.encode())
        run('docker', 'exec', name, 'useradd', '--create-home', 'outsider')
        for account, allowed in [('sysadmin', True), ('outsider', False)]:
            result = subprocess.run(
                ['docker', 'exec', '--interactive', name, 'runuser', '-u', account,
                 '--', 'su', '-', 'root', '-c', 'id -un'],
                input=password + '\n', capture_output=True, text=True)
            assert (result.returncode == 0 and result.stdout.strip() == 'root') == allowed, result
        print('PASS: su to root permitted for sysadmin and denied for another user')
    finally:
        run('docker', 'rm', '--force', name)


if __name__ == '__main__':
    main()
