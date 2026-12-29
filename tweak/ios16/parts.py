"""What the package has for iOS 16 only, from what the scripts in scripts/ left in build/."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'build'
TWEAKS = 'Library/MobileSubstrate/DynamicLibraries/'
SHARE = 'usr/share/encore-lite/'

LIBRARIES = {
    'usr/lib/EncoreApps16.dylib': BUILD / 'mobile/EncoreApps16.dylib',
    'usr/lib/swift/libswiftObservation.dylib': BUILD / 'observation/libswiftObservation.dylib',
    'usr/lib/swift/libswiftSynchronization.dylib': BUILD / 'synchronization/libswiftSynchronization.dylib',
    'usr/lib/swift/libswift_errno.dylib': BUILD / 'swift-darwin/libswift_errno.dylib',
    'usr/lib/swift/libswift_stdio.dylib': BUILD / 'swift-darwin/libswift_stdio.dylib',
    'usr/lib/swift/libswift_signal.dylib': BUILD / 'swift-signal/libswift_signal.dylib',
    'System/Library/Frameworks/ImagePlayground.framework/ImagePlayground': BUILD / 'image-playground/ImagePlayground',
    'System/Library/Frameworks/ContactProvider.framework/ContactProvider': BUILD / 'contacts/ContactProvider',
}


def programs(embeds, side_by_side):
    """`embeds`: encore-patch copies the libraries from one folder into the apps (kProvided16 in system.h)."""
    libraries = LIBRARIES
    if embeds: libraries = {'usr/lib/encore-lite/' + p.name: side_by_side(p) for p in libraries.values()}
    else:       # /System is read-only on some rootful jailbreaks (relocatedPaths in ../patcher/main.mm)
        libraries = {('usr/lib/encore-lite/' + p.name if name.startswith('System/') else name): p for name, p in libraries.items()}
    return {**libraries, TWEAKS + 'EncoreUIKit16.dylib': BUILD / 'uikit/EncoreUIKit16.dylib'}


def texts(data):
    return {TWEAKS + 'EncoreUIKit16.plist': ROOT / 'shims/uikit/EncoreUIKit16.plist', **{SHARE + p.name: p for p in sorted(data.iterdir()) if p.is_file()}}
