#!/usr/bin/env python3
"""The log names the functions that got a stand-in, and those that nothing provides, of the app and of its extensions (issues 69 and 132)."""
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

TOOL = Path(__file__).resolve().parents[2] / 'build/tweak/host/encore-patch'


def build(path, install, source, *links):
    subprocess.run(['clang', '-target', 'arm64-apple-macos13', '-dynamiclib', '-Wl,-fixup_chains,-headerpad,0x400',
                    '-install_name', install, *links, '-x', 'c', '-', '-o', path], input=source, text=True, check=True)


def test(work):
    app = work / 'Example.app'
    extension = app / 'PlugIns/Example.appex'
    extension.mkdir(parents=True)
    for name in ('forced.txt', 'catalog.tsv', 'split-overlays.txt'):
        (work / name).write_text('')
    names = ['_$s7SwiftUI6test%03dyyF' % i for i in range(300)]
    declarations = ''.join(f'void f{i}(void) __asm__("{name}");' for i, name in enumerate(names))
    build(work / 'system.dylib', '/System/Library/Frameworks/SwiftUI.framework/SwiftUI',
          declarations + ''.join(f'void f{i}(void) {{}}' for i in range(len(names))))
    build(work / 'compat.dylib', '/usr/lib/EncoreApps16.dylib', 'int other;')
    build(app / 'Main', '@rpath/Example', declarations + 'void run(void) {' +
          ''.join(f'f{i}();' for i in range(len(names))) + '}', work / 'system.dylib')
    shutil.copyfile(app / 'Main', extension / 'Example')
    findings = work / 'findings.tsv'
    findings.write_text(''.join(f'unresolved\tSwiftUI\t{n}\n' for n in names))
    result = subprocess.run([TOOL, 'rewrite', app, work / 'output', work, work / 'compat.dylib',
                             '--tbds', work, '--findings', findings], text=True, capture_output=True, check=True)
    log = result.stdout + result.stderr
    assert log.count('300 stand-ins') == 2, log[:400]
    for kind in ('stand-in', 'nothing provides'):
        parts = [re.findall(kind + r': (\S+)', part) for part in log.split('300 stand-ins')[1:]]
        for seen in parts:                                  # no more than the log can take
            assert len(seen) == len(set(seen)) == 250 and set(seen) <= set(names), (kind, len(seen))
    assert (work / 'output/Main').read_bytes() == (work / 'output/PlugIns/Example.appex/Example').read_bytes()


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        test(Path(tmp))
    print('Stand-in reporting passed')
