#!/usr/bin/env python3
"""Prepare public dependencies and build the on-device EncoreApps16 library."""
import argparse
from pathlib import Path
import subprocess
import sys

import build_local_compat as base

SCRIPTS = Path(__file__).resolve().parent
BUILD = base.ROOT / 'build'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--cache', type=Path, default=BUILD / 'ios16-cache/dyld_shared_cache_arm64',
                        help='main iOS 16 dyld shared cache file with its subcaches alongside')
    args = parser.parse_args()
    if not args.cache.is_file():
        parser.error(f'No iOS 16 cache at {args.cache}. Pass --cache /path/to/dyld_shared_cache_arm64')
    if not (base.OPUS / 'lib/libopus.a').is_file():
        parser.error('Install Opus with brew install opus or set ENCORE_OPUS_PREFIX to its installation prefix.')

    def run(*args):
        subprocess.run(args, check=True, cwd=base.ROOT)

    swift = BUILD / 'modern/swiftrt/swift-6.4.2'
    if not all((swift / path).is_file() for path in ('include/swift/RemoteInspection/Records.h',
                                                    'stdlib/public/LLVMSupport/SmallVector.cpp',
                                                    'lib/Demangling/Demangler.cpp')):
        run('bash', SCRIPTS / 'modern/swiftrt/fetch_sources.sh')
    run(sys.executable, SCRIPTS / 'build_ios16_tbds.py', '--cache', args.cache.resolve())
    run(sys.executable, SCRIPTS / 'build_mobile.py')
    print(BUILD / 'mobile/EncoreApps16.dylib')


if __name__ == '__main__':
    main()
