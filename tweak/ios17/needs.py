"""What apps need and neither iOS nor the library has.

  needs.py needs.tsv [17.0 ...]      needs.tsv: the output of `encore-patch needs` on a phone

An app names what is as old as its minimum version strongly, and all newer things weakly, behind checks. So a strong name that is missing is
one the app counts on: these are the gaps to fill, the ones that most apps need first."""
import collections
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def main():
    apps = collections.defaultdict(set); total = set()
    for line in open(sys.argv[1]):
        app, _minimum, _program, library, name = line.rstrip('\n').split('\t')
        apps[library, name].add(app); total.add(app)
    for version in sys.argv[2:] or ['17.0']:
        ref = ROOT / 'build/ios17/ref' / version
        have = set((ref / 'have.txt').read_text().split('\n'))
        ours = set(subprocess.check_output(['nm', '-gjU', ref / 'compat/EncoreApps17.dylib'], text=True).split())
        new = [k for k in apps if k[1] not in have]
        # A requirement newer than a protocol the system has: Swift leaves it out of an app's conformance by itself.
        old = {n[:-2] for n in have if n.endswith('Mp')}
        gaps = sorted((k for k in new if k[1] not in ours and not (k[1].endswith('Tq') and any(k[1].startswith(k[1][:i + 1]) and k[1][:i] in old
                       for i, c in enumerate(k[1]) if c == 'P'))), key=lambda k: (-len(apps[k]), k))
        names = subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(k[1] for k in gaps), capture_output=True, text=True).stdout.split('\n')
        print('iOS %s, %d apps: they need %d names it lacks, %d are missing still' % (version, len(total), len(new), len(gaps)))
        for (library, name), plain in zip(gaps, names):
            print(len(apps[library, name]), library, '|', plain[:200], '|', ','.join(sorted(a.split('.')[-1] for a in apps[library, name]))[:80])


main()
