"""How much of what apps name of iOS 18 an iOS 17 with our library has.

  coverage.py [17.0 ...] [-v framework]      after reference.py 18.6 and build_compat.py; -v: the missing names of one framework

The names are the list of what real apps import (shims/missing/wanted.txt) and, if there is one, a list of your own
(local/apps/wanted.txt), as far as iOS 18.6 has them. All that iOS 18.6 exports is no measure: most of it is not for apps."""
import collections
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
REF = ROOT / 'build/ios17/ref'


def main():
    arguments = sys.argv[1:]; verbose = arguments.pop(arguments.index('-v') + 1) if '-v' in arguments else None
    read = lambda p: {l.split()[0] for l in p.read_text().split('\n') if l.strip()} if p.exists() else set()
    listed = (read(ROOT / 'shims/missing/wanted.txt') | read(ROOT / 'local/apps/wanted.txt')) & read(REF / '18.6/have.txt')
    listed = {n for n in listed if not n.endswith('ZMV')}       # descriptors of static properties: only a key path of a type needs one
    home = {}
    for tbd in (REF / '18.6/tbds').rglob('*.tbd'):
        for name in re.findall(r"[\s\[,]'?([_$][\w$.]+)'?(?=[\s,\]])", tbd.read_text(errors='replace')):
            if name in listed: home.setdefault(name, tbd.name.split('.')[0])
    for version in [a for a in arguments if a != '-v'] or ['17.0']:
        have = read(REF / version / 'have.txt'); old = {n[:-2] for n in have if n.endswith('Mp')}
        # a requirement newer than a protocol the system has: Swift leaves it out by itself
        new = {n for n in listed - have if not (n.endswith('Tq') and any(c == 'P' and n[:i] in old for i, c in enumerate(n)))}
        ours = set(subprocess.check_output(['nm', '-gjU', REF / version / 'compat/EncoreApps17.dylib'], text=True).split())
        missing = new - ours
        if verbose:
            names = sorted(n for n in missing if home.get(n) == verbose)
            print(subprocess.run(['xcrun', 'swift-demangle'], input='\n'.join(names), capture_output=True, text=True).stdout); continue
        count, left = (collections.Counter(home.get(n, '?') for n in s) for s in (new, missing))
        print('iOS %s: apps name %d things of iOS 18 it lacks; we give %d (%d%%)' % (version, len(new), len(new & ours), 100 * len(new & ours) // len(new)))
        print('  missing: ' + ', '.join('%s %d of %d' % (f, n, count[f]) for f, n in left.most_common(40)))


main()
