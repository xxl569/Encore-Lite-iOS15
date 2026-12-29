#!/usr/bin/env python3
"""The iOS 17 half: whatever a patched or exported app takes from Encore's library is in that library, on each of iOS 17.0 to 17.3.

  system17.py [bundle id ...]

A name that is not there stops an app as it opens, or as it gets to that place. The other tests patch for iOS 16. Needs tweak/build.py.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / 'tweak'), str(ROOT / 'tweak/tests')]
from ios17.parts import BUILD, SYSTEMS  # noqa: E402
from parity_macho import TOOL  # noqa: E402
import macho  # noqa: E402

APPS = ['com.anthropic.claude', 'com.soundcloud.TouchApp', 'com.getdropbox.Dropbox', 'com.chromanoir.Zeit', 'me.proton.lumo', 'org.linuxdo.community']
MACHO = b'\xcf\xfa\xed\xfe'


def lacking(files, exports):
    """`files`: (name, contents). What they import from Encore's library that it does not have, without being ready for that (weak)."""
    programs, bad = 0, []
    for name, data in files:
        if data[:4] != MACHO: continue
        programs += 1
        try: entries = macho.parse_imports(data)['entries']
        except ValueError: continue                      # an older format, where nothing is changed
        bad += ['%s: %s' % (name, e['name']) for e in entries if (e['libpath'] or '').endswith('/EncoreApps16.dylib') and not e['weak'] and e['name'] not in exports]
    return programs, bad


def one(args):
    bundle, system = args
    app = next((ROOT / 'local/rewrite' / bundle / 'decrypted/Payload').glob('*.app')); reference = BUILD / 'ref' / system; libraries = BUILD / 'signed' / system
    out = []
    exports = set(subprocess.check_output(['nm', '-gjU', libraries / 'EncoreApps16.dylib'], text=True).split())
    env = dict(os.environ, ENCORE_SYSTEM='17')
    with tempfile.TemporaryDirectory(prefix='encore-system17') as d:
        d = Path(d); (d / 'f').write_text(''); data = reference / 'compat/data'
        r = subprocess.run([TOOL, 'rewrite', app, d / 'new', data, libraries / 'EncoreApps16.dylib', '--tbds', reference / 'tbds', '--findings', d / 'f', '--embed', libraries], capture_output=True, text=True, env=env)
        out.append(('patched', *(lacking(((str(p.relative_to(d / 'new')), p.read_bytes()) for p in (d / 'new').rglob('*') if p.is_file()), exports) if not r.returncode else (0, [r.stderr[-300:]]))))
        copy = d / app.name; subprocess.run(['cp', '-cR', app, copy], check=True); shutil.copytree(libraries, d / 'libraries')
        r = subprocess.run([TOOL, 'standalone', copy, d / 'app.ipa', data, d / 'libraries', reference / 'tbds', d / 'f'], capture_output=True, text=True, env=env)
        if r.returncode: out.append(('exported', 0, [r.stderr[-300:]]))
        else:
            with zipfile.ZipFile(d / 'app.ipa') as z: out.append(('exported', *lacking(((n, z.read(n)) for n in z.namelist() if not n.endswith('/')), exports)))
    return bundle, system, out


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('apps', nargs='*'); wrong = 0
    with ThreadPoolExecutor(4) as pool:
        for bundle, system, results in pool.map(one, [(b, s) for b in ap.parse_args().apps or APPS for s in SYSTEMS]):
            for kind, programs, bad in results:
                print('%-26s iOS %s, %-8s %3d programs, %d wrong' % (bundle, system, kind, programs, len(bad)), flush=True)
                for line in bad[:6]: print('    ' + line)
                wrong += len(bad) or not programs
    return 1 if wrong else 0


if __name__ == '__main__':
    sys.exit(main())
