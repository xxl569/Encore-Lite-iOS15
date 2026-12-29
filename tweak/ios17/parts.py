"""What the package has for iOS 17 only: the libraries and lists build_compat.py made, in a folder for each version of iOS 17 (system.h)."""
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/ios17'
SYSTEMS = ('17.0', '17.1', '17.2', '17.3')
NAMES = ('EncoreApps16.dylib', 'libswift_errno.dylib', 'libswift_stdio.dylib', 'libswift_signal.dylib')        # the first as the shims look for it


def programs(embeds, _side_by_side=None):
    if not embeds: return {}            # no rootful jailbreak of iOS 17 has been tried
    out = {}
    for system in SYSTEMS:
        for name in NAMES:
            source, signed = BUILD / 'ref' / system / 'compat' / name.replace('EncoreApps16', 'EncoreApps17'), BUILD / 'signed' / system / name
            signed.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(source, signed)
            subprocess.run(['codesign', '--remove-signature', signed], capture_output=True)
            subprocess.run(['ldid', '-S', signed], check=True)
            out['usr/lib/encore-lite/%s/%s' % (system, name)] = signed
    return out


def texts(embeds):
    return {'usr/share/encore-lite/%s/%s' % (system, p.name): p for system in SYSTEMS if embeds for p in sorted((BUILD / 'ref' / system / 'compat/data').iterdir())}
