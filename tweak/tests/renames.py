#!/usr/bin/env python3
"""Both rewriters rename the same imports, and EncoreApps16 has every name they are renamed to. A missing one is NULL in every app that uses
it, and nothing else notices. Needs the library (scripts/build_mobile.py)."""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
import rewrite_app  # noqa: E402

ELSEWHERE = {'_encore_availability_check'}      # only in EncoreModern16


def main():
    source = (ROOT / 'tweak/patcher/rewrite.cpp').read_text()
    table = source[source.index('kRenamed = {'):]
    native = dict(re.findall(r'\{"([^"]+)",\s*"([^"]+)"\}', table[:table.index('\n};')]))
    assert native == rewrite_app.RENAMED_IMPORTS, set(native.items()) ^ set(rewrite_app.RENAMED_IMPORTS.items())
    exports = set(subprocess.check_output(['nm', '-gjU', ROOT / 'build/mobile/EncoreApps16.dylib'], text=True).split())
    missing = set(native.values()) - exports - ELSEWHERE
    assert not missing, 'EncoreApps16 lacks ' + ', '.join(sorted(missing))
    print(f'{len(native)} renamed imports, all in EncoreApps16')


if __name__ == '__main__':
    main()
