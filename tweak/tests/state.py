#!/usr/bin/env python3
"""Check how `encore-patch auto` starts and ends, with a made-up phone on the Mac: a state folder that is a link to nowhere, and runs that
are started although nothing is new (issue 110). On RootHide such a run must not write anything, or launchd starts the next one for it.
"""
import os
import plistlib
import struct
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / 'build/tweak/host/encore-patch'


class Phone:
    def __init__(self, root, system='16'):
        self.root, self.system, self.more, self.tool = root, system, {}, TOOL
        self.apps, self.state = root / 'var/containers/Bundle/Application', root / 'var/lib/encore-lite'
        self.choices, self.log = root / 'private/var/tmp/encore-choices', root / 'var/log/encore-patch.log'
        for p in (self.apps / '.jbroot-0123', self.state.parent, self.choices.parent, self.log.parent):
            p.mkdir(parents=True)

    def rootless(self):
        self.tool, jb = TOOL.with_name('encore-patch-rootless'), self.root / 'var/jb'
        self.state, self.shared = self.root / 'var/root/Library/encore-lite', jb / 'var/lib/encore-lite'
        self.log = jb / 'var/log/encore-patch.log'
        for p in (self.state.parent, self.shared.parent, self.log.parent): p.mkdir(parents=True)

    def auto(self):
        """As launchd starts it. Says whether it was a whole run: that takes four seconds at least."""
        began = time.time()
        with self.log.open('a') as log:
            self.code = subprocess.run([self.tool, 'auto'], stdout=log, stderr=log, timeout=50,
                                       env={**os.environ, 'ENCORE_TEST_ROOT': str(self.root), 'ENCORE_SYSTEM': self.system, **self.more}).returncode
        return time.time() - began > 3.5

    def app(self, uuid, program=True):
        """One for an iOS that no Mac has either: it is listed, and nothing is done to it."""
        path = self.apps / uuid / 'App.app'
        path.mkdir(parents=True)
        (path / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable': 'App', 'CFBundleIdentifier': 'com.example.' + uuid.lower(), 'MinimumOSVersion': '99.0', 'CFBundleVersion': '1'}))
        if program:
            self.program(path)
        return path

    @staticmethod
    def program(path):
        commands = struct.pack('<6I', 0x32, 24, 2, 15 << 16, 0, 0) + struct.pack('<6I', 0x2c, 24, 0x4000, 0x4000, 1, 0)
        (path / 'App').write_bytes(struct.pack('<8I', 0xFEEDFACF, 0x100000C, 0, 2, 2, len(commands), 0, 0) + commands)

    def listed(self):
        return {a['id'] for a in plistlib.loads((self.state / 'status.plist').read_bytes())}

    def everything(self):
        """What launchd would take for a change."""
        return {p: (s.st_ino, s.st_mtime_ns, s.st_ctime_ns, s.st_size) for p in [self.root, *self.root.rglob('*')] for s in [p.lstat()]}


def quiet(phone, what):
    before = phone.everything()
    assert not phone.auto() and phone.code == 0, what + ': a whole run, although nothing is new'
    assert phone.everything() == before, what + ': it wrote something'


def whole(phone, what):
    assert phone.auto() and phone.code == 0, what + ': should have been a whole run'


def link(phone, target, aside=True):
    phone.state.symlink_to(target)
    phone.app('A')
    whole(phone, 'first')
    assert phone.state.is_symlink() != aside and phone.listed() == {'com.example.a'}
    kept = phone.state.with_name('encore-lite.broken')
    assert kept.is_symlink() == aside
    if aside:
        assert os.readlink(kept) == str(target) and str(target) in phone.log.read_text()
    quiet(phone, 'after a link')


def nowhere(phone): link(phone, phone.root / 'var/gone/encore-lite')
def itself(phone): link(phone, phone.state)


def somewhere(phone):
    (phone.root / 'kept').mkdir()
    (phone.root / 'kept/skip.plist').write_bytes(plistlib.dumps(['com.example.other']))
    link(phone, phone.root / 'kept', aside=False)
    assert plistlib.loads((phone.state / 'skip.plist').read_bytes()) == ['com.example.other']


def a_file(phone):
    phone.state.write_text('x')
    phone.state.with_name('encore-lite.broken').write_text('older')
    whole(phone, 'file')
    assert phone.state.is_dir() and phone.state.with_name('encore-lite.broken-2').read_text() == 'x'
    assert phone.state.with_name('encore-lite.broken').read_text() == 'older'


def impossible(phone):
    """Its reason is said once, not each time: the log is below what launchd watches."""
    phone.state.parent.rmdir()
    phone.state.parent.write_text('')
    assert not phone.auto() and phone.code == 1
    said = phone.log.read_text()
    assert said.startswith('encore-patch: cannot create ') and said.count('\n') == 1 and 'irectory' in said, said
    before = phone.everything()
    assert not phone.auto() and phone.code == 1 and phone.everything() == before, phone.log.read_text()


def arrival(phone):
    phone.app('A')
    whole(phone, 'first')
    (phone.apps / '.jbroot-0123/new').write_text('x')
    quiet(phone, "RootHide's folder")
    phone.app('B')
    whole(phone, 'new app')
    assert phone.listed() == {'com.example.a', 'com.example.b'}
    quiet(phone, 'after an app')


def replaced(phone):
    path = phone.app('A')
    whole(phone, 'first')
    phone.program(path)
    whole(phone, 'another program')
    phone.state.joinpath('status.plist').unlink()
    whole(phone, 'no list')
    quiet(phone, 'after a list')


def asked(phone):
    whole(phone, 'first')
    (phone.choices / 'clean').write_text('clean')
    whole(phone, 'request')
    (phone.choices / '.manual').write_text('')
    whole(phone, 'manual')
    quiet(phone, 'after manual')


def later(phone):
    whole(phone, 'first')
    seen = phone.state / 'seen'
    began, rest = seen.read_text().split('\n', 1)
    seen.write_text('%d\n%s' % (int(began) - 1600, rest))
    quiet(phone, 'after 27 minutes')
    for other in (int(began) - 1750, int(began) + 9000):
        seen.write_text('%d\n%s' % (other, rest))
        whole(phone, 'time')


def late(phone):
    """iOS 17: the program comes long after its folder, which stays as it was."""
    path = phone.app('A', program=False)
    timer = threading.Timer(8, phone.program, [path])
    timer.start()
    whole(phone, 'waiting')
    assert (path / 'App').exists() and phone.listed() == {'com.example.a'}
    quiet(phone, 'after waiting')


def libraries(phone):
    """An app for an old iOS is listed if a library in it was built for a newer one than this and cannot start without what this one lacks."""
    stub = phone.root / 'System.tbd'
    stub.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\ninstall-name: '/usr/lib/libSystem.B.dylib'\nexports:\n"
                    "  - targets: [ arm64-ios ]\n    symbols: [ _encore_not_there, _getpid, dyld_stub_binder ]\n...\n")
    code = {'lacks': 'int encore_not_there(void); int f(void) { return encore_not_there(); }', 'has': 'int getpid(void); int f(void) { return getpid(); }',
            'weak': 'int encore_not_there(void) __attribute__((weak_import)); int f(void) { return encore_not_there ? 1 : 0; }'}
    for name, version in (('lacks', '99.0'), ('has', '99.0'), ('weak', '99.0'), ('old', '15.0')):
        path = phone.app(name)
        info = plistlib.loads((path / 'Info.plist').read_bytes())
        (path / 'Info.plist').write_bytes(plistlib.dumps({**info, 'MinimumOSVersion': '15.0'}))
        framework = path / 'Frameworks/Kit.framework'
        framework.mkdir(parents=True)
        (framework / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable': 'Kit'}))
        (framework / 'Kit.c').write_text(code.get(name, code['lacks']))
        subprocess.run(['clang', '-target', 'arm64-apple-ios' + version, '-dynamiclib', '-nostdlib', '-isysroot', '/', framework / 'Kit.c', stub, '-o', framework / 'Kit'], check=True, capture_output=True)
    whole(phone, 'libraries')
    listed = {a['id']: a for a in plistlib.loads((phone.state / 'status.plist').read_bytes())}
    assert set(listed) == {'com.example.lacks'} and listed['com.example.lacks']['minimum'] == '99.0', listed
    waits = plistlib.loads((phone.choices.parent / 'encore-launch.plist').read_bytes())['waits']
    assert [Path(p).parent.name for p in waits] == ['lacks'], waits


def anyway(phone):
    """An app that runs without a patch is left as it is, unless that is asked for or it was patched before (HEPIQ, which lost its patch in an update)."""
    phone.more = {'ENCORE_TEST_IOS': '16.7' if phone.system == '16' else '17.3'}
    path = phone.app('A')
    (path / 'Info.plist').write_bytes(plistlib.dumps({**plistlib.loads((path / 'Info.plist').read_bytes()), 'MinimumOSVersion': '18.0'}))

    def state():
        return {a['id']: a['state'] for a in plistlib.loads((phone.state / 'status.plist').read_bytes())}['com.example.a']

    whole(phone, 'first')
    assert state() == 'runs' and 'decrypting' not in phone.log.read_text()
    (phone.choices / 'com.example.a').write_text('adapt')
    whole(phone, 'asked for')           # as far as it gets here: there is no helper that decrypts
    error = plistlib.loads((phone.state / 'result.plist').read_bytes())['com.example.a']['error']
    assert error.startswith('decryption failed') and state() == 'runs', (error, state())
    record = phone.state / 'apps/com.example.a/record.plist'
    record.parent.mkdir(parents=True, exist_ok=True)
    record.write_bytes(plistlib.dumps({'path': 'of the version before', 'version': '0', 'files': [], 'embedded': [], 'decrypted': False}))
    (phone.state / 'failures.plist').unlink()       # of asking: it counts as three tries
    tried = phone.log.read_text().count('decrypting')
    phone.program(path)
    os.utime(path)
    whole(phone, 'patched before')
    assert state() in ('waiting', 'failed') and phone.log.read_text().count('decrypting') > tried, state()


def stopped(phone):
    """Stop ends the helper, leaves the app as it is and is no failure. The app is not tried again until that is asked for."""
    phone.more = {'ENCORE_TEST_IOS': '16.7' if phone.system == '16' else '17.3'}
    path = phone.app('A')
    (path / 'Info.plist').write_bytes(plistlib.dumps({**plistlib.loads((path / 'Info.plist').read_bytes()), 'MinimumOSVersion': '18.0'}))
    record = phone.state / 'apps/com.example.a/record.plist'
    record.parent.mkdir(parents=True)
    record.write_bytes(plistlib.dumps({'path': 'of the version before', 'version': '0', 'files': [], 'embedded': [], 'decrypted': False}))
    helper = phone.root / 'usr/libexec/encore-lite/decrypt'
    helper.parent.mkdir(parents=True)
    helper.write_text('#!/bin/sh\necho $$ > "%s/helper"\nexec sleep 40\n' % phone.root)
    helper.chmod(0o755)
    before, seen = (path / 'App').read_bytes(), {}

    def stop():
        while not (phone.root / 'helper').exists():
            time.sleep(0.1)
        seen.update(plistlib.loads((phone.state / 'working.plist').read_bytes()))
        (phone.choices / 'com.example.a').write_text('stop')
    threading.Thread(target=stop, daemon=True).start()
    began = time.time()
    whole(phone, 'stopped')
    assert time.time() - began < 30, 'it did not stop'
    assert seen['step'] == 'Decrypting' and seen['stoppable'] and not seen['keeps'], seen
    pid = int((phone.root / 'helper').read_text())
    assert subprocess.run(['ps', '-p', str(pid)], capture_output=True).returncode, 'the helper still runs'
    listed = plistlib.loads((phone.state / 'status.plist').read_bytes())[0]
    assert listed['state'] == 'restored' and 'reason' not in listed, listed
    result = plistlib.loads((phone.state / 'result.plist').read_bytes())['com.example.a']
    assert result['action'] == 'stop' and not result['error'], result
    assert (path / 'App').read_bytes() == before and not (phone.state / 'working.plist').exists()
    assert not list((phone.root / 'private/var/tmp').glob('encore-patch-*')) and not list(phone.choices.iterdir())
    assert phone.log.read_text().count('decrypting') == 1, 'it was tried again'
    phone.app('B')
    (phone.choices / 'com.example.b').write_text('stop')        # before its turn
    whole(phone, 'another app')
    assert phone.log.read_text().count('decrypting') == 1 and 'com.example.b' in plistlib.loads((phone.state / 'skip.plist').read_bytes())


def shared(phone):
    """Rootless: the lists are also where the control app can read them, if it is not let into root's folder (issue 143)."""
    phone.rootless()
    phone.app('A')
    whole(phone, 'first')
    lists = {p.name for p in phone.shared.iterdir()}
    assert {'status.plist', 'names.plist'} <= lists and 'working.plist' not in lists, lists
    assert phone.shared.stat().st_mode & 0o777 == 0o755 and all(p.stat().st_mode & 0o777 == 0o644 for p in phone.shared.iterdir())
    for p in phone.shared.iterdir():
        assert p.read_bytes() == (phone.state / p.name).read_bytes(), p.name
    quiet(phone, 'rootless')
    (phone.choices / 'com.example.a').write_text('leave')
    whole(phone, 'a request')
    assert plistlib.loads((phone.shared / 'skip.plist').read_bytes()) == ['com.example.a']
    assert (phone.shared / 'result.plist').read_bytes() == (phone.state / 'result.plist').read_bytes()
    for p in phone.shared.iterdir(): p.unlink()             # as before the first run of a version that has it
    whole(phone, 'without the lists')
    assert (phone.shared / 'status.plist').exists()


def main():
    cases = [(c, '16') for c in (shared, stopped, anyway, libraries, nowhere, itself, somewhere, a_file, impossible, arrival, replaced, asked, later)] + [(c, '17') for c in (nowhere, late, arrival, anyway, stopped)]

    def one(case):
        with tempfile.TemporaryDirectory(prefix='encore-state') as d:
            phone = Phone(Path(d).resolve(), case[1])
            try:
                case[0](phone)
            except Exception as e:
                return '%s on iOS %s: %r\n%s' % (case[0].__name__, case[1], e, phone.log.read_text() if phone.log.exists() else '')

    with ThreadPoolExecutor(len(cases)) as pool:         # they mostly sleep
        wrong = [w for w in pool.map(one, cases) if w]
    print('\n'.join(wrong) or '%d cases of how a run starts and ends' % len(cases))
    sys.exit(bool(wrong))


if __name__ == '__main__':
    main()
