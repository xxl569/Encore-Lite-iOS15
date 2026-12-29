"""Compile the original Lite shims in the mobile build's temporary directory."""
from pathlib import Path
import subprocess

from apple_platform import target_platform

SOURCE = Path(__file__).resolve().parents[1] / 'shims/baseline'

# Module names are part of the Swift ABI. Compile the Binding bridge against
# the SDK's SwiftUI before building our own module of the same name.
DESKTOP = {
    'dts/dts': 'DeveloperToolsSupport',
    'dshim/attrs': 'Dispatch',
    'edinit/initwrapper': 'EncoreDispatchInit',
    'streamcompat/stream': 'EncoreStreamCompat',
    'swiftui_shim/impl/bridge': 'EncoreSwiftUIBridgeImpl',
    'swiftui_shim/support/support': 'EncoreBindingSupport',
    'swiftui_shim/swiftui': 'SwiftUI',
    'array_fix/array_fix': 'EncoreArrayFix',
    'foundation_shim/fs': 'fs',
}
CATALYST = {
    'dispatchshim/ds': 'EncoreDispatchShim',
    'unitcurve/uc': 'EncoreUnitCurve',
    'staticarray/helper': 'EncoreStaticArrayHelper',
    'arraybridge/helper': 'EncoreArrayBridge',
    'traitbridge/tb': 'EncoreTraitBridge',
    'envtrait/envtrait': 'EncoreEnvTrait',
    'sui27/sui27': 'EncoreSwiftUI27',
    'transitions/tr': 'EncoreTransitions',
    'placeholder/ph': 'EncorePlaceholder',
}


def compile_objects(out, sdk):
    out.mkdir(parents=True, exist_ok=True)
    frameworks = sdk / 'System/iOSSupport/System/Library/Frameworks'
    for name, module in {**DESKTOP, **CATALYST}.items():
        obj = out / (name + '.o')
        obj.parent.mkdir(parents=True, exist_ok=True)
        flags = ['swiftc', '-sdk', sdk, '-module-name', module, '-parse-as-library', '-emit-object']
        if name in CATALYST:
            flags += ['-target', 'arm64-apple-ios16.0-macabi', '-F', frameworks, '-swift-version', '5',
                      '-O', '-whole-module-optimization']
            if module in ('EncoreUnitCurve', 'EncoreTraitBridge', 'EncoreSwiftUI27', 'EncoreTransitions', 'EncorePlaceholder'):
                flags.append('-enable-library-evolution')
        else:
            flags += ['-target', 'arm64-apple-macosx14.0', '-Onone' if module == 'EncoreArrayFix' else '-O']
            if module not in ('EncoreArrayFix', 'EncoreSwiftUIBridgeImpl', 'fs'):
                flags.append('-enable-library-evolution')
            if module == 'Dispatch':
                flags += ['-I', SOURCE / 'dshim']
            if module == 'EncoreBindingSupport':
                flags += ['-emit-module', '-emit-module-path', out / 'EncoreBindingSupport.swiftmodule']
            if module == 'SwiftUI':
                flags += ['-I', out]
        subprocess.run([*flags, SOURCE / (name + '.swift'), '-o', obj], check=True)
        if name in CATALYST:
            target_platform(obj, preserve_minimum=True)

    for source in sorted(SOURCE.rglob('*.s')):
        obj = out / source.relative_to(SOURCE).with_suffix('.o')
        obj.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(['clang', '-target', 'arm64-apple-macosx14.0', '-c', source, '-o', obj], check=True)
