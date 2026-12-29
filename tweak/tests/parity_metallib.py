#!/usr/bin/env python3
"""Compare the C++ shader converter with scripts/modern/retarget_metallib.py on real libraries, byte for byte.

  parity_metallib.py [folder ...]     default: every .metallib under local/rewrite/*/decrypted
"""
import hashlib
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts/modern'))
import retarget_metallib  # noqa: E402

TOOL = ROOT / 'build/tweak/host/encore-patch'


def native(data):
    with tempfile.TemporaryDirectory() as d:
        given, out = Path(d) / 'in', Path(d) / 'out'
        given.write_bytes(data)
        r = subprocess.run([str(TOOL), 'metallib', str(given), str(out)], capture_output=True, text=True)
        return out.read_bytes() if out.exists() else None, r.stdout[-300:] + r.stderr[-300:]


def compare(path):
    data = Path(path).read_bytes()
    want, report = retarget_metallib.retarget_bytes(data)
    got, said = native(data)
    if want != got:
        at = next((i for i, (a, b) in enumerate(zip(want or b'', got or b'')) if a != b), None)
        return path, 'DIFFERENT (python %s, native %s, first at %s) %s' % (want and len(want), got and len(got), at, said), 0, 0
    if want:                                            # until 0.5.5 it said iOS 16.7: that is done again, and the shaders are the same then
        old = bytearray(want)
        old[0x0e:0x10] = b'\x07\0'
        again = retarget_metallib.retarget_bytes(bytes(old))[0]
        blobs = [[f.blob for f in retarget_metallib.read_metallib(d).funcs] for d in (want, again or data)]
        if blobs[0] != blobs[1] or native(bytes(old))[0] != again or native(want)[0]:
            return path, 'DIFFERENT when it is done again', 0, 0
    return path, 'same' if want else 'same (nothing to convert)', len(report.get('converted', ())), len(report.get('failed', ()))


def main():
    roots = [Path(a) for a in sys.argv[1:]] or [ROOT / 'local/rewrite']
    seen, files = set(), []
    for root in roots:
        for p in sorted(root.rglob('*.metallib')):
            if not p.is_file() or (len(sys.argv) == 1 and '/decrypted/' not in str(p)):
                continue
            h = hashlib.sha256(p.read_bytes()).digest()
            if h not in seen:
                seen.add(h)
                files.append(str(p))
    bad = shaders = left = 0
    with ProcessPoolExecutor(6) as pool:
        for path, status, converted, failed in pool.map(compare, files):
            shaders += converted
            left += failed
            if not status.startswith('same'):
                bad += 1
                print(path[-90:], status)
    print('%d different libraries, %d shaders converted, %d left alone, %d mismatches' % (len(files), shaders, left, bad))
    return 1 if bad or not files else 0


if __name__ == '__main__':
    sys.exit(main())
