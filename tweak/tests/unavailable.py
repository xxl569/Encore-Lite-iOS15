#!/usr/bin/env python3
"""Exercise library-only findings in both rewriters without an app or a device."""
import subprocess
import tempfile
from pathlib import Path

from parity_macho import COMPAT, TOOL, macho, ra


def dylib(out, name, source, *links):
    subprocess.run(['clang', '-target', 'arm64-apple-macos13', '-dynamiclib',
                    '-Wl,-fixup_chains,-headerpad,0x400', '-install_name', name, *links, '-x', 'c', '-',
                    '-o', out], input=source, text=True, check=True)


def test(work):
    app = work / 'Example.app'
    app.mkdir()
    ra.IOS16_TBDS = str(work)
    for filename in ('catalog.tsv', 'forced.txt', 'split-overlays.txt'):
        (work / filename).write_text('')
    source = 'int covered, uncovered; int moved __asm__("_$s5Later5moved");'
    client = 'extern int covered, uncovered; extern int moved __asm__("_$s5Later5moved"); void *refs[] = {&covered, &uncovered, &moved};'
    dylib(work / 'compat.dylib', COMPAT, 'int covered;')
    (work / 'libswiftEarlier.dylib.tbd').write_text('_$s5Later5moved\n')
    for label, path in [('system', '/System/Library/Frameworks/Later.framework/Later'),
                        ('bundled', '@rpath/Later.framework/Later')]:
        dylib(work / 'provider.dylib', path, source)
        dylib(app / label, '@rpath/' + label, client, work / 'provider.dylib')
    for case in ('present', 'missing', 'listed', 'forced', 'collision'):
        unavailable = case in ('missing', 'listed')
        if case == 'listed':
            # A saved finding must not supersede known system exports.
            (work / 'Later.tbd').write_text('_covered _uncovered _$s5Later5moved\n')
            ra._tbd_cache.clear()
        findings = work / 'findings.tsv'
        findings.write_text('unavailable\tLater\t\n' if unavailable else '')
        forced = case == 'forced'
        (work / 'forced.txt').write_text('_covered\n' if forced else '')
        collision = case == 'collision'
        if collision:
            findings.write_text('unresolved\tLater\t_covered\noverlay\tLater\t_$s5Later5moved\n')
            (work / 'catalog.tsv').write_text('Later\t_uncovered\n')
        out = work / case
        subprocess.run([TOOL, 'rewrite', app, out, work, work / 'compat.dylib', '--tbds', work,
                        '--findings', findings], check=True)
        for label in ('system', 'bundled'):
            ra.rewrite_macho(app / label, work / 'reference',
                             {('Later', '_uncovered')} if collision else set(),
                             {'Later': {'_covered'}} if collision else {}, {'_covered'}, {'_covered'} if forced else set(), COMPAT,
                             overlay_symbols={'Later': {'_$s5Later5moved'}} if collision else {},
                             unavailable_libs={'Later'} if unavailable else set())
            native = (out / label).read_bytes()
            assert native == (work / 'reference').read_bytes(), (label, unavailable)
            entries = {e['name']: (e['leaf'], e['weak']) for e in macho.parse_imports(native)['entries']}
            if (case == 'missing' or collision) and label == 'system':
                assert entries['_covered'] == ('EncoreApps16', 0), entries
                assert entries['_uncovered'] == ('Later', 1), entries
                assert entries['_$s5Later5moved'] == ('libswiftLater' if collision else 'libswiftEarlier', 0), entries
            elif forced and label == 'system':
                assert entries.pop('_covered') == ('EncoreApps16', 0)
                assert set(entries.values()) == {('Later', 0)}, entries
            else:
                assert '/usr/lib/swift/libswiftLater.dylib' not in macho.parse_imports(native)['ord_libs']
                assert len(entries) == 3 and set(entries.values()) == {('Later', 0)}, entries


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as folder:
        test(Path(folder))
    print('Unavailable provider tests passed')
