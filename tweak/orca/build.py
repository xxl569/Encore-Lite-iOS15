"""Build the optional Orca plug-in using a local copy of the iOS 16.3 translator."""
from pathlib import Path
import subprocess as sp
import sys

HERE = Path(__file__).resolve().parent


def build(checkout, desktop, out):
    checkout, desktop, out = map(Path, (checkout, desktop, out))
    out.mkdir(parents=True, exist_ok=True)
    header = out / 'OrcaWebKit163.h'
    sp.run(['codesign', '--verify', '--strict', desktop], check=True)
    web = desktop / 'Contents/Resources/app.asar.unpacked/out/mobile-web'
    sp.run(['node', HERE / 'generate.mjs', checkout, web, header], check=True)
    lib = out / 'EncoreOrca.dylib'
    sp.run(['xcrun', '--sdk', 'iphoneos', 'clang', '-target', 'arm64-apple-ios16.0', '-mcpu=apple-a9',
            '-Wall', '-Werror', '-O2', '-fvisibility=hidden', '-fobjc-arc', '-I', out,
            '-dynamiclib', '-install_name', '@rpath/EncoreOrca.dylib', HERE / 'EncoreOrca.m',
            '-framework', 'Foundation', '-framework', 'WebKit', '-o', lib], check=True)
    sp.run(['strip', '-x', lib], check=True)
    sp.run(['ldid', '-Cadhoc', '-S', lib], check=True)
    sp.run(['codesign', '--verify', '--strict', lib], check=True)
    (out / 'EncoreOrca.plist').write_bytes((HERE / 'EncoreOrca.plist').read_bytes())
    (out / 'Orca-LICENSE').write_bytes((checkout / 'LICENSE').read_bytes())


if __name__ == '__main__':
    build(*sys.argv[1:])
