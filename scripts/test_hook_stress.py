#!/usr/bin/env python3
"""Hook functions through ElleKit on the phone while other threads allocate, with and without shims/common/ElleKitRepair.h.

  test_hook_stress.py [runs [plain]]      plain: as ElleKit is, which waits for ever or crashes
"""
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PHONE = ROOT / 'local/takeover/phone'
sys.path.insert(0, str(ROOT / 'scripts'))
from apple_platform import target_platform  # noqa: E402


def main():
    runs = int(sys.argv[1]) if len(sys.argv) > 1 else 20
    sdk = subprocess.check_output(['xcrun', '--show-sdk-path'], text=True).strip()
    plain = ['-DENCORE_PLAIN', '-DencoreRepairElleKit(f)=(void)0'] if 'plain' in sys.argv else []
    bad = 0
    with tempfile.TemporaryDirectory() as d:
        for name, flags in (('threads', plain), ('alone', ['-DENCORE_ALONE', *plain])):
            out, at = Path(d) / name, '/private/var/tmp/hook-stress-' + name
            subprocess.run(['clang', '-target', 'arm64-apple-ios16.0-macabi', '-isysroot', sdk, '-O1', '-Wall', '-Wno-unused-function', *flags,
                            ROOT / 'tests/mobile/hook_stress.c', '-o', out], check=True)
            target_platform(out, device=True)
            subprocess.run(['ldid', '-S' + str(ROOT / 'tweak/patcher/entitlements.plist'), out], check=True)
            subprocess.run([PHONE, 'cat > %s && chmod 755 %s' % (at, at)], input=out.read_bytes(), check=True)
            said = subprocess.run([PHONE, 'n=0; while [ $n -lt %d ]; do %s 2>/dev/null; echo "= $?"; n=$((n+1)); done; rm -f %s' % (runs, at, at)],
                                  capture_output=True, text=True).stdout
            ends = Counter(line[2:] for line in said.splitlines() if line.startswith('= '))
            print('%-9s' % name, ', '.join('%d %s' % (n, {'0': 'fine', '142': 'waited for ever', '138': 'SIGBUS', '139': 'SIGSEGV'}.get(code, 'ended with ' + code))
                                         for code, n in ends.most_common()), '|', next((l for l in said.splitlines() if not l.startswith('=')), ''))
            bad += sum(n for code, n in ends.items() if code != '0') + (runs - sum(ends.values()))
    sys.exit(bool(bad))


if __name__ == '__main__':
    main()
