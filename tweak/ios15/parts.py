"""打包 iOS 15 专属兼容库、伴随运行库与数据表（由 tweak/ios15/build_compat.py 生成）。"""
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build/ios15'
SYSTEM = os.environ.get('ENCORE_IOS15_VERSION', '15.6')
TWEAKS = 'Library/MobileSubstrate/DynamicLibraries/'
SHARE = 'usr/share/encore-lite/'

# install 路径（嵌入模式下统一放进 usr/lib/encore-lite/<basename>）
LIBRARIES = {
    'usr/lib/EncoreApps16.dylib': 'EncoreApps15.dylib',
    'usr/lib/swift/libswiftObservation.dylib': 'libswiftObservation.dylib',
    'usr/lib/swift/libswiftSynchronization.dylib': 'libswiftSynchronization.dylib',
    'usr/lib/swift/libswift_errno.dylib': 'libswift_errno.dylib',
    'usr/lib/swift/libswift_stdio.dylib': 'libswift_stdio.dylib',
    'usr/lib/swift/libswift_signal.dylib': 'libswift_signal.dylib',
    'System/Library/Frameworks/ImagePlayground.framework/ImagePlayground': 'ImagePlayground',
    'System/Library/Frameworks/ContactProvider.framework/ContactProvider': 'ContactProvider',
}


def _sign_copy(source: Path, dest: Path, embeds: bool) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, dest)
    if embeds and dest.name != 'EncoreApps16.dylib':
        deps = subprocess.check_output(['otool', '-L', str(dest)], text=True)
        if '/usr/lib/EncoreApps16.dylib' in deps:
            subprocess.run(['install_name_tool', '-change', '/usr/lib/EncoreApps16.dylib',
                            '@loader_path/EncoreApps16.dylib', str(dest)], check=True)
    subprocess.run(['codesign', '--remove-signature', str(dest)], capture_output=True)
    subprocess.run(['ldid', '-S', str(dest)], check=True)
    return dest


def programs(embeds, _side_by_side=None):
    compat = BUILD / 'ref' / SYSTEM / 'compat'
    signed_dir = BUILD / 'signed' / SYSTEM
    out = {}
    for target_rel, src_name in LIBRARIES.items():
        src = compat / src_name
        dst_name = Path(target_rel).name
        signed = _sign_copy(src, signed_dir / dst_name, embeds)
        if embeds:
            out['usr/lib/encore-lite/' + dst_name] = signed
        else:
            key = ('usr/lib/encore-lite/' + dst_name) if target_rel.startswith('System/') else target_rel
            out[key] = signed
    uikit = ROOT / 'build/uikit/EncoreUIKit16.dylib'
    if uikit.exists():
        signed_uikit = _sign_copy(uikit, signed_dir / 'EncoreUIKit16.dylib', False)
        out[TWEAKS + 'EncoreUIKit16.dylib'] = signed_uikit
    return out


def texts(embeds=True):
    data_dir = BUILD / 'ref' / SYSTEM / 'compat/data'
    out = {TWEAKS + 'EncoreUIKit16.plist': ROOT / 'shims/uikit/EncoreUIKit16.plist'}
    for p in sorted(data_dir.iterdir()):
        if p.is_file():
            out[SHARE + p.name] = p
    return out
