#!/usr/bin/env python3
"""What a version of iOS 17 has, read from its dyld cache: build/ios17/ref/<version>/{cache,tbds,have.txt}, and build/ios17/sdk.txt.

  reference.py 17.2 <folder with dyld_shared_cache_arm64e>

The cache is in Apple's firmware: ipsw extract --dyld --dyld-arch arm64e --remote <address of the .ipsw>. Needs numpy."""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
import build_ios16_tbds as stubs  # noqa: E402


def names(path):
    text, out = path.read_text(errors='ignore'), set()
    for kind, body in re.findall(r"(symbols|weak-symbols|thread-local-symbols|objc-classes|objc-eh-types|objc-ivars):\s*\[(.*?)\]", text, re.S):
        for a, b in re.findall(r"'([^']+)'|([^\s,']+)", body):
            name = a or b
            if kind == 'objc-classes': out |= {'_OBJC_CLASS_$_' + name, '_OBJC_METACLASS_$_' + name}
            elif not name.startswith('$ld$'): out.add(name)
    return out


def every(files):
    out = set()
    with ThreadPoolExecutor(6) as pool:
        for found in pool.map(names, files): out |= found
    return out


def public(path, wanted=stubs.wanted):
    """Also the libraries of /usr/lib, which build_ios16_tbds leaves out."""
    return wanted(path) or re.fullmatch(r'/usr/lib/lib[^/]+\.dylib', path) is not None


def main():
    version, folder = sys.argv[1], Path(sys.argv[2]).resolve()
    here = ROOT / 'build/ios17/ref' / version
    here.mkdir(parents=True, exist_ok=True)
    link = here / 'cache'
    if link.is_symlink(): link.unlink()
    link.symlink_to(folder)
    stubs.OUT, stubs.wanted = here / 'tbds', public
    cache = folder / 'dyld_shared_cache_arm64e'
    sys.argv = ['x', '--cache', str(cache)]
    stubs.main()
    images = sorted(stubs.dsc.Cache(str(cache)).by_path)
    (here / 'tbds/_cache_images.txt').write_text('\n'.join(images) + '\n')
    have = every((here / 'tbds').glob('*.tbd'))
    (here / 'have.txt').write_text('\n'.join(sorted(have)))
    sdk = ROOT / 'build/ios17/sdk.txt'
    if not sdk.exists():
        base = Path(subprocess.check_output(['xcrun', '--show-sdk-path'], text=True).strip())
        sdk.write_text('\n'.join(sorted(every(p for d in ('System/iOSSupport', 'System/Library/Frameworks', 'System/Library/SubFrameworks', 'usr/lib') for p in (base / d).rglob('*.tbd') if not p.is_symlink()))))
    print(version, len(images), 'images', len(have), 'names')


if __name__ == '__main__':
    main()
