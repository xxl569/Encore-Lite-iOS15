"""Compiling and linking for iOS 17 with Apple's command line tools only, which have no SDK of iOS.

As for iOS 16 (scripts/build_local_compat.py, ../build.py), sources are compiled against the Mac's SDK, whose Catalyst side has UIKit and
the rest, and marked as iOS afterwards. The linker gets what the systems themselves export (reference.py) instead of an SDK's stubs."""
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent.parent / 'scripts')]
from apple_platform import target_platform  # noqa: E402
from reference import names  # noqa: E402


# With Xcode installed and chosen too, xcrun would mix its compilers with the SDK of the command line tools.
if 'DEVELOPER_DIR' not in os.environ and Path('/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/lib/swift/Swift.swiftmodule/arm64e-apple-ios-macabi.swiftinterface').exists():
    os.environ['DEVELOPER_DIR'] = '/Library/Developer/CommandLineTools'


def tell(*command): return subprocess.check_output(['xcrun', *command], text=True).strip()


SDK = tell('--show-sdk-path')
SDK_VERSION = tell('--show-sdk-version')
SUPPORT = SDK + '/System/iOSSupport'
# For Catalyst the compilers take the chip of a Mac, whose instructions the A10 of some iPads with iOS 17 lacks (../tests/instructions.py).
CLANG = ['-mcpu=apple-a9', '-isysroot', SDK, '-iframework', SUPPORT + '/System/Library/Frameworks', '-isystem', SUPPORT + '/usr/include']
SWIFT = ['-target-cpu', 'apple-a9', '-sdk', SDK, '-F', SUPPORT + '/System/Library/Frameworks', '-I', SUPPORT + '/usr/include', '-Xfrontend', '-disable-force-load-symbols']
# What an SDK of iOS gives by itself. The first: names of CoreFoundation are found there and not where Foundation gives them again.
ALWAYS = ['libSystem.B.dylib', 'libobjc.A.dylib', 'libc++.1.dylib', 'libc++abi.dylib', 'libicucore.A.dylib']


def target(version, architecture='arm64'): return '%s-apple-ios%s-macabi' % (architecture, version)


def as_ios(path, out=None):
    """What was compiled for Catalyst as a file for iOS with the same minimum."""
    out = out or path
    if out != path: out.write_bytes(path.read_bytes())
    target_platform(out, device=True, preserve_minimum=True)
    return out


def write_stub(path, library, exported):
    path.write_text("--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\ninstall-name: '%s'\nexports:\n  - targets: [ arm64-ios ]\n    symbols: [ %s ]\n...\n"
                    % (library, ', '.join("'%s'" % n for n in sorted(exported))))


def newest_stubs(folder, system, frameworks):
    """Stubs with the names of the Mac's SDK under the phone's paths, for those no system read has yet. Only weak references want them."""
    folder.mkdir(exist_ok=True)
    out = []
    overlays = {p.name: p for r in (SDK, SUPPORT) for p in Path(r, 'usr/lib/swift').glob('libswift*.tbd')}
    for name, path in sorted(overlays.items()):
        if (system / (path.stem + '.dylib.tbd')).exists():
            out.append(folder / name); write_stub(out[-1], '/usr/lib/swift/%s.dylib' % path.stem, names(path))
    for name in frameworks:             # the half of SwiftUI that iOS 18 split off is reached through the whole
        files = {p.resolve() for r in (SDK, SUPPORT) for d in ('Frameworks', 'SubFrameworks') for n in ([name, 'SwiftUICore'] if name == 'SwiftUI' else [name])
                 for p in Path(r, 'System/Library', d, n + '.framework').glob('*.tbd')}
        exported = set().union(*map(names, files))
        if exported: out.append(folder / (name + '.tbd')); write_stub(out[-1], '/System/Library/Frameworks/%s.framework/%s' % (name, name), exported)
    return out


def link_library(out, objects, install_name, version, system, newer, frameworks, more=()):
    """The linker's command. A name is looked for in the system the library is for, then in the newer one, then in the Mac's SDK, because it
    may have moved since. Frameworks are optional, as they were with -weak_framework; Swift's libraries are not, if this system has them."""
    frameworks = ['CoreFoundation', 'DeveloperToolsSupport', *frameworks]
    have = lambda folder, found: [folder / n for n in found if (folder / n).exists()]
    overlays = lambda folder: sorted(p.name for p in folder.glob('libswift*.tbd'))
    required = have(system, [n + '.tbd' for n in ALWAYS])
    optional = [*have(system, [n + '.tbd' for n in frameworks])]
    later = [*have(newer, [n + '.tbd' for n in frameworks]), *have(newer, overlays(newer)), *newest_stubs(out.parent / 'newest', system, frameworks)]
    weak = lambda files: [a for f in files for a in ('-weak_library', f)]
    return ['xcrun', 'ld', '-dylib', '-arch', 'arm64', '-platform_version', 'ios', version, SDK_VERSION, '-o', out, *objects, '-install_name', install_name,
            '-dead_strip', '-dead_strip_dylibs', '-ignore_auto_link', *more, *required, *weak(optional), *have(system, overlays(system)), *weak(later),
            tell('clang', '-print-resource-dir') + '/lib/darwin/libclang_rt.ios.a']
