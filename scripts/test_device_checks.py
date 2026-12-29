#!/usr/bin/env python3
"""Run tests/device/Checks.m on a rootful test phone with the package installed: test_device_checks.py --phone HELPER. The phone has to be unlocked."""
import argparse
import plistlib
import subprocess as sp
import tempfile
import time
from pathlib import Path

from apple_platform import target_platform

ROOT = Path(__file__).resolve().parents[1]
APP, OUT = '/Applications/EncoreChecks.app', '/private/var/tmp/encore-checks.txt'


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--phone', required=True)
    phone = ap.parse_args().phone

    def remote(command, data=None):
        return sp.run([phone, command], input=data, capture_output=True).stdout.decode()
    sdk = sp.check_output(['xcrun', '--show-sdk-path'], text=True).strip()
    support = sdk + '/System/iOSSupport/'
    with tempfile.TemporaryDirectory() as d:
        program = Path(d) / 'EncoreChecks'
        sp.run(['clang', '-target', 'arm64-apple-ios16.0-macabi', '-isysroot', sdk, '-mcpu=apple-a9', '-fobjc-arc', '-O1', '-Wall', '-Wno-unguarded-availability-new', '-Wno-property-attribute-mismatch', '-iframework', support + 'System/Library/Frameworks',
                '-isystem', support + 'usr/include', '-framework', 'UIKit', '-framework', 'Foundation', '-framework', 'CoreGraphics', '-framework', 'WebKit', ROOT / 'tests/device/Checks.m', '-o', program], check=True)
        target_platform(program, device=True)
        rights = plistlib.loads((ROOT / 'tweak/app/entitlements.plist').read_bytes())
        rights['application-identifier'] = 'dev.px86.encorechecks'
        (Path(d) / 'e.plist').write_bytes(plistlib.dumps(rights))
        sp.run(['ldid', '-S%s/e.plist' % d, program], check=True)
        info = plistlib.dumps({'CFBundleIdentifier': 'dev.px86.encorechecks', 'CFBundleExecutable': 'EncoreChecks', 'CFBundleName': 'Checks', 'CFBundlePackageType': 'APPL',
                               'CFBundleVersion': '1', 'MinimumOSVersion': '16.0', 'UIDeviceFamily': [1], 'UILaunchScreen': {}, 'LSRequiresIPhoneOS': True})
        remote(f'mkdir -p {APP}; cat > {APP}/EncoreChecks; chmod 755 {APP}/EncoreChecks', program.read_bytes())
        remote(f'cat > {APP}/Info.plist; uicache -p {APP}', info)
    failed = 0
    try:
        for start in ('first', 'second'):
            remote(f'rm -f {OUT} {OUT}.done; touch {OUT}; chown mobile {OUT}; ' + (f'touch {OUT}.second; ' if start == 'second' else f'rm -f {OUT}.second; ')
                   + 'sh /private/var/tmp/i16ui.sh wake >/dev/null 2>&1; uiopen --bundleid dev.px86.encorechecks')
            for _ in range(20):
                time.sleep(1)
                if 'yes' in remote(f'[ -e {OUT}.done ] && echo yes'):
                    break
            else:
                print('FAIL: the', start, 'start did not finish')
                failed += 1
            said = remote(f'cat {OUT}')
            print(f'--- {start} start\n{said}', end='')
            failed += said.count('FAIL') + (not said)
    finally:
        remote(f'uicache -u {APP}; rm -rf {APP} {OUT} {OUT}.done {OUT}.second')
    return 1 if failed else 0


if __name__ == '__main__':
    raise SystemExit(main())
