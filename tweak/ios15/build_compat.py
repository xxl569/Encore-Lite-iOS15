#!/usr/bin/env python3
"""构建 iOS 15.6.1 专属兼容库与全部伴随运行库（全部 minOS=15.0）。

用法:
  python3 tweak/ios15/build_compat.py 15.6 [WANTED]

前置输入:
  1. scripts/modern/swiftrt/fetch_sources.sh （Swift 6.4.2 源码，用于 RangeSet 与 Demangler/Packs）
  2. python3 tweak/ios15/reference.py 15.6 <iOS 15.6.1 cache 目录>
  3. python3 tweak/ios15/reference.py 18.6 <iOS 18.6 cache 目录>

产出（位于 build/ios15/ref/<VERSION>/compat/）:
  - EncoreApps15.dylib（install_name=/usr/lib/EncoreApps16.dylib）
  - libswiftObservation.dylib
  - libswiftSynchronization.dylib
  - libswift_errno.dylib / libswift_stdio.dylib / libswift_signal.dylib
  - ImagePlayground / ContactProvider
  - data/{split-overlays.txt, forced.txt, catalog.tsv}
"""
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
IOS17 = ROOT / 'tweak/ios17'
sys.path[:0] = [str(HERE), str(IOS17), str(ROOT / 'scripts')]

import compat_symbols  # noqa: E402
import mac_sdk  # noqa: E402
from salvage import salvage, type_names  # noqa: E402
from without_dups import without_dups  # noqa: E402

VERSION = sys.argv[1] if len(sys.argv) > 1 else '15.6'
REF = ROOT / 'build/ios15/ref' / VERSION
SHIMS = ROOT / 'shims'
OUT = REF / 'compat'
SWIFT_SOURCES = ROOT / 'build/modern/swiftrt/swift-6.4.2/stdlib/public/core'
MIN_IOS = '15.0'
TARGET = mac_sdk.target(MIN_IOS)

# 关键：禁用隐式 _StringProcessing 导入，避免 iOS 15 缺少 libswift_StringProcessing.dylib 导致 dyld 拒载
SWIFT = [
    'xcrun', 'swiftc', *mac_sdk.SWIFT, '-target', TARGET, '-O', '-wmo',
    '-enable-library-evolution', '-parse-as-library', '-suppress-warnings',
    '-Xfrontend', '-disable-availability-checking',
    '-Xfrontend', '-disable-autolink-frameworks',
    '-Xfrontend', '-disable-cross-import-overlays',
    '-Xfrontend', '-disable-implicit-string-processing-module-import',
]
CLANG = ['clang', '-target', TARGET, *mac_sdk.CLANG, '-O2', '-w', '-DENCORE_SYSTEM=15']

# 固定独立 Swift 模块（不经 salvage 裁剪，直接编译）
MODULES = [
    ('EncoreConcurrency', ['subviews/Concurrency.swift'], None, []),
    ('EncoreAsyncDefault', ['mobile/AsyncIteratorNext.swift'], None, []),
    ('EncoreAsyncNext', ['missing/runtime/AsyncNext.swift'], None, []),
    ('EncoreContinuations', ['mobile/Continuations.swift'], None, []),
    ('EncoreCodable128', ['missing/runtime/CodableInt128.swift'], 'Swift', []),
    ('EncoreCurrency', ['missing/runtime/CurrencyNotation.swift'], None, []),
    ('EncoreTaskExecutors', ['missing/runtime/TaskExecutors.swift'], 'Swift', ['-Xfrontend', '-enable-builtin-module']),
    ('EncoreVDSP', ['missing/runtime/VDSPStatistics.swift'], None, []),
    ('MarketplaceKit', ['marketplace/AppDistributor.swift'], None, []),
    ('ContactProvider', ['contact-provider/Availability.swift', '../tweak/ios17/compat/Contacts17.swift'], None, []),
    ('ImagePlayground', ['image-playground/Availability.swift'], None, []),
    ('EncoreControls', ['controls/ControlCenter.swift'], 'WidgetKit', []),
    ('E17Controls', ['../tweak/ios17/compat/Controls17.swift', '../tweak/ios17/compat/Window17.swift'], 'SwiftUI', []),
    ('E17Scroll', ['../tweak/ios17/compat/Scroll17.swift'], None, []),
    ('E17DiscreteFormat', ['../tweak/ios17/compat/DiscreteFormat17.swift'], 'Foundation', []),
    ('EncoreMobileModifiers', ['subviews/MobileModifiers.swift'], 'SwiftUI', ['-DENCORE_MOBILE']),
    ('EncoreWidgetKitMissing', ['missing/swiftui/Controls.swift', '../tweak/ios17/compat/Widgets17.swift'], 'WidgetKit', []),
    ('EncoreWidgetsMore', ['widgets/Widgets.swift'], 'WidgetKit', []),
    ('EncorePasskeys', ['missing/frameworks/Passkeys.swift'], 'AuthenticationServices', []),
    ('EncoreIntents', ['mobile/StoreKitTransactions.swift'], None, []),
    ('EncoreStoreAdditions', ['missing/uikit/StoreKitAdditions.swift'], None, []),
    ('EncoreTraits15', ['../tweak/ios15/compat/Traits15.swift'], 'UIKit', ['-import-objc-header', str(HERE / 'compat/Traits15.h')]),
    ('EncoreLockedCamera', ['../tweak/ios17/compat/LockedCamera17.swift'], 'LockedCameraCapture', []),
    ('EncoreParameterDefaults', ['intents/ParameterDefaults.swift'], None, []),
    ('EncoreParameters', ['intents/Parameters.swift'], None, []),
    ('EncoreIntentFiles', ['intents/Files.swift'], None, []),
    ('EncoreIntentDisplay', ['intents/Display.swift'], None, []),
    ('EncoreShortcuts', ['intents/Shortcuts.swift'], None, []),
    ('EncoreAppIntentsAdditions', ['missing/frameworks/AppIntents.swift'], 'AppIntents', []),
    ('EncoreAppShortcuts', ['missing/frameworks/AppShortcuts.swift'], 'AppIntents', []),
    ('EncoreCameraCapture', ['missing/frameworks/CameraCapture.swift'], '_AVKit_SwiftUI', []),
    ('EncoreExportStates', ['missing/frameworks/ExportStates.swift'], 'AVFoundation', []),
    ('EncoreTranslationSeam', ['missing/frameworks/Translation.swift'], 'Translation', []),
    ('EncoreFoundationMore', ['missing/frameworks/FoundationMore.swift'], 'Foundation', []),
    ('EncoreAccessibility', ['missing/small/Accessibility.swift'], 'Accessibility', []),
    ('EncoreAccessibilityMore', ['mobile/Accessibility.swift'], None, []),
    ('EncoreDirections', ['missing/small/Directions.swift'], 'SwiftUI', []),
    ('EncoreToolPicker', ['missing/small/ToolPicker.swift'], 'PencilKit', []),
    ('EncoreIntentControls', ['missing/swiftui/IntentControls.swift'], '_AppIntents_SwiftUI', []),
    ('EncoreUIKitMore', ['missing/uikit/UIKitMore.swift'], 'UIKit', []),
    ('EncoreUIKitOverlay', ['missing/uikit/UIKitOverlay.swift'], None, []),
    ('EncorePassKit', ['missing/uikit/PassKitAdditions.swift'], 'PassKit', ['-import-objc-header', str(SHIMS / 'missing/uikit/PassKitSeam.h')]),
    ('CoreGraphics', ['missing/runtime/CGSizeHashable.swift'], None, ['-Xfrontend', '-import-underlying-module']),
    ('Synchronization', [
        'synchronization/Atomic.swift', 'synchronization/Mutex.swift',
        'synchronization/Representations.swift', 'synchronization/MoreRepresentations.swift',
        'missing/runtime/AtomicInt.swift',
    ], None, [f for n in ('StaticExclusiveOnly', 'RawLayout', 'BuiltinModule') for f in ('-enable-experimental-feature', n)]),
    ('EncoreTaskGroups', ['mobile/TaskGroups.swift'], None, ['-DENCORE_MOBILE']),
    ('EncoreTaskLocals', ['mobile/TaskLocals.swift'], None, []),
    ('EncoreSymbolImages', ['mobile/SymbolImages.swift'], None, []),
    ('EncoreExecutorDefaults', ['missing/runtime/ExecutorDefaults.swift'], 'Swift', []),
    ('EncoreActivityKit15', ['../tweak/ios15/compat/ActivityKit15.swift'], 'ActivityKit', []),
    ('EncoreContactAccess', ['missing/swiftui/ported/ContactAccess.swift'], 'ContactsUI', []),
    ('EncoreTranslationTask', ['missing/swiftui/ported/TranslationTask.swift'], '_Translation_SwiftUI', []),
    ('EncoreVision', ['missing/frameworks/Vision.swift'], 'Vision', ['-import-objc-header', str(SHIMS / 'missing/frameworks/VisionBridge.h')]),
    ('EncoreNfc17', ['../tweak/ios17/compat/Nfc17.swift'], 'CoreNFC', []),
    ('EncoreNfcScene17', ['../tweak/ios17/compat/NfcScene17.swift'], '_CoreNFC_UIKit', []),
    ('Encore17', ['../tweak/ios17/compat/Encore17.swift'], None, []),
    ('EncoreSwift26', ['../tweak/ios17/compat/Swift26.swift'], 'Swift', []),
    ('EncoreSpan', ['../tweak/ios17/compat/Span26.swift'], 'Swift', ['-enable-experimental-feature', 'LifetimeDependence']),
    ('EncoreStoreKit26', ['../tweak/ios17/compat/StoreKit26.swift'], 'StoreKit', []),
    ('EncoreSmall26', ['../tweak/ios17/compat/Small26.swift'], None, []),
    ('EncoreClock15', ['../tweak/ios15/compat/Clock15.swift'], 'Swift', []),
    ('EncoreArraySpec15', ['../tweak/ios15/compat/ArraySpec15.swift'], 'Swift', []),
    ('EncoreOS15', ['../tweak/ios15/compat/OSLock15.swift'], 'os', []),
    ('EncoreFoundation15', ['../tweak/ios15/compat/Foundation15.swift'], 'Foundation', []),
    ('EncoreLocale15', ['../tweak/ios15/compat/Locale15.swift'], 'Foundation', []),
    ('EncoreSwiftUI15', ['../tweak/ios15/compat/SwiftUI15.swift'], 'SwiftUI', []),
    ('EncoreCoord15', ['../tweak/ios15/compat/SwiftUI15Coord.swift'], 'SwiftUI', []),
    ('EncoreLayout15', ['../tweak/ios15/compat/SwiftUI15Layout.swift'], 'SwiftUI', []),
    ('EncorePlaceholder15', ['../tweak/ios15/compat/SwiftUI15Placeholder.swift'], None, []),
    ('EncoreUIKit15', ['../tweak/ios15/compat/UIKit15.swift'], 'UIKit', []),
    ('EncoreAccessibilityNotif15', ['missing/uikit/AccessibilityNotifications.swift'], 'Accessibility', []),
    ('EncoreAccessibilityAttr15', ['missing/uikit/AccessibilityAttributes.swift'], 'Accessibility', []),
    ('EncoreSection15', ['subviews/Section.swift'], None, []),
    ('EncoreStringProcessing15', ['../tweak/ios15/compat/StringProcessing15.swift'], '_StringProcessing', []),
    ('EncoreStreamCompat', ['baseline/streamcompat/stream.swift'], None, []),
    ('Dispatch@attrs', ['baseline/dshim/attrs.swift'], 'Dispatch', ['-I', str(SHIMS / 'baseline/dshim')]),
    ('EncoreDispatchInit', ['baseline/edinit/initwrapper.swift'], None, []),
    ('EncoreDispatchShim', ['baseline/dispatchshim/ds.swift'], None, []),
    ('EncoreUnitCurve', ['baseline/unitcurve/uc.swift'], None, []),
    ('EncoreLazyState', ['lazystate/LazyState.swift'], None, []),
    ('EncoreTransitions', ['baseline/transitions/tr.swift'], None, []),
]

DEDUPED = {}
EDITS = {
    'missing/uikit/UIKitSwift.swift': [(r'(?s)// MARK: - UIPresentationController\.traitOverrides.*?(?=\n// MARK:)', '')],
    'subviews/MobileModifiers.swift': [(r'content\.tag\(tag\)', 'content'), (r'content\.task\([^\n]*, action\)', 'content')],
    'missing/swiftui/Mesh.swift': [(r'EncoreSwiftUIMissing::Resolved', 'Resolved')],
    'missing/swiftui/SmallValues.swift': [(r'EncoreSwiftUIMissing::Resolved', 'Resolved')],
    'missing/swiftui/Rest.swift': [(r'(?m)^extension View \{ public func defaultHoverEffect.*$', ''), (r'Image\(name, bundle: bundle\)', 'Image(self)')],
    'missing/swiftui/MoreAPI.swift': [(r'EncoreSwiftUIMissing::Resolved', 'Resolved'), (r'Image\(name, bundle: bundle\)', 'Image(self)')],
    'missing/swiftui/SmallTypes.swift': [(r'Image\(name\(of: resource\), bundle: bundle\(of: resource\)\)', 'Image(resource)'), (r'(?m)^private func (?:name|bundle)\(of resource: ImageResource\).*$', '')],
    'missing/swiftui/Later.swift': [(r'(?m)^    @_disfavoredOverload public init<RowValue: Identifiable>\(wrappedValue.*\n.*\n    \}$', '')],
    'missing/storeui/StoreKitMore.swift': [(
        r'@_silgen_name\("encore_make_period"\)\nprivate func makePeriod\(.*',
        '''@_silgen_name("encore_period_from_string") private func period(_ text: String) throws -> Product.SubscriptionPeriod
private func makePeriod(_ unit: Product.SubscriptionPeriod.Unit, _ value: Int) -> Product.SubscriptionPeriod {
    try! period("P\\(value)" + (unit == .day ? "D" : unit == .week ? "W" : unit == .month ? "M" : "Y"))
}''',
    )],
    'missing/swiftui/Scrolling.swift': [
        (r'(?m)^@_silgen_name\("\$s7SwiftUI14ScrollGeometryV13contentOffset(?:.*\n)+?\}\n', ''),
        (r'(?m)^@_silgen_name\("encore_scroll_behavior"\)\n@MainActor private func scrollBehavior\([^\n]+\n',
         '@MainActor private func scrollBehavior(_ content: AnyView, _ paging: Bool, _ snap: Int, _ custom: Any?) -> AnyView { content }\n'),
    ],
    'missing/swiftui/Conformances.swift': [
        (r'(?m)^extension Never: @retroactive ShapeStyle \{\}\n', ''),
    ],
    'missing/swiftui/Modifiers.swift': [
        (r'(?s)extension Layout \{\r?\n.*?EmptyView\._makeView\(view: root\[\\\.encoreNothing\], inputs: inputs\)\r?\n    \}\r?\n\}\r?\n', ''),
    ],
    'baseline/transitions/tr.swift': [
        (r'self = \.push\(from: t\.edge\)', 'self = .move(edge: t.edge)'),
    ],
    'subviews/SubviewCollections.swift': [
        (r'(?m)^\s*fileprivate let form: FormStyleConfiguration\.Content\?\r?\n', ''),
        (r'(?m)^\s*form = nil\r?\n', ''),
        (r'(?s)\s*init\(form: FormStyleConfiguration\.Content\)\s*\{[^}]*\}\r?\n', '\n'),
        (r'(?s)if let form = \(base as\? SubviewsCollection\)\?\.form, isSectionResult\(Result\.self\)\s*\{\s*form\s*\}\s*else\s*\{\s*(_VariadicView\.Tree\([^\r\n]+)\s*\}', r'\1'),
    ],
    'subviews/Sections.swift': [
        (r'(?s)let all: \[SectionConfiguration\]\s*if let form = view as\? FormStyleConfiguration\.Content\s*\{.*?\}\s*else\s*\{\s*(all = sections\(parts\(view, ContainerValues\(\)\)\))\s*\}', r'let all: [SectionConfiguration] = sections(parts(view, ContainerValues()))'),
    ],
}


def folder(name, *without):
    return [str(p.relative_to(SHIMS)) for p in sorted((SHIMS / name).glob('*.swift')) if p.stem not in without]


SALVAGED = [
    ('EncoreSwiftUIMissing', folder('missing/swiftui', 'Controls', 'IntentControls', 'Styles', 'MapKitContent', 'StoreKitSubscriptions'), 'SwiftUI', []),
    ('EncoreViews', folder('subviews', 'Concurrency', 'MobileModifiers', 'RepresentableTracking', 'ScrollTargets', 'MobileWindow', 'Window', 'Section'), 'SwiftUI', ['-DENCORE_MOBILE']),
    ('CoreLocationSeam', ['location/LocationSessions.swift', 'location/Monitor.swift'], 'CoreLocation', ['-import-objc-header', str(SHIMS / 'location/LocationSessions.h')]),
    ('EncoreChartsMissing', ['missing/frameworks/Charts.swift', 'missing/frameworks/ChartsScroll.swift'], 'Charts', []),
    ('EncoreStoreUI', folder('missing/storeui', 'StoreKitMore') + ['missing/swiftui/StoreKitSubscriptions.swift'], '_StoreKit_SwiftUI', []),
    ('EncoreStoreKitMore', ['missing/storeui/StoreKitMore.swift'], 'StoreKit', []),
    ('EncoreMapKitMissing', ['missing/swiftui/MapKitContent.swift'], '_MapKit_SwiftUI', []),
    ('EncoreMore17', ['../tweak/ios17/compat/More17.swift'], 'SwiftUI', []),
    ('EncoreGlass17', ['../tweak/ios17/compat/Glass17.swift'], 'SwiftUI', []),
    ('EncoreWidgets17', ['../tweak/ios17/compat/MoreWidgets17.swift'], 'WidgetKit', []),
    ('EncoreStdlib17', ['missing/runtime/StdlibInternals.swift'], 'Swift', []),
    *(('Encore' + n, ['../tweak/ios17/compat/%s.swift' % n], abi, []) for n, abi in (
        ('Symbols17', 'Symbols'), ('StoreKit17', 'StoreKit'), ('Intents17', 'AppIntents'),
        ('CoreML17', 'CoreML'), ('Vision17', 'Vision'), ('Extensions17', 'ExtensionFoundation'),
        ('Health17', 'HealthKit'), ('Authentication17', 'LocalAuthentication'), ('Location17', 'CoreLocation'),
    )),
    ('EncoreFinance17', ['../tweak/ios17/compat/Finance17.swift'], 'FinanceKit', []),
    ('EncoreSmall17', ['../tweak/ios17/compat/Small17.swift'], None, []),
    ('EncoreRecurrence', ['missing/frameworks/Recurrence.swift'], 'Foundation', []),
    ('EncorePredicate', ['../tweak/ios17/compat/Predicate17.swift'], 'Foundation', []),
    ('EncoreNewer', ['newer/Functions.swift'], None, []),
    ('EncoreTips', ['../tweak/ios17/compat/Tips17.swift'], 'TipKit', []),
    ('EncoreInt128', folder('missing/runtime/Int128'), 'Swift',
     ['-Onone', '-enable-builtin-module'] + [a for v in ('6.0', '6.2', '6.4') for a in ('-Xfrontend', '-define-availability', '-Xfrontend', 'SwiftStdlib %s:iOS 15.0' % v)]),
    ('EncoreLimitedAvailability', ['older16/LimitedAvailability.swift'], 'SwiftUI', []),
    ('EncoreWebSignIn', ['../tweak/ios17/compat/WebSignIn17.swift'], '_AuthenticationServices_SwiftUI', []),
    ('EncoreConcurrencyMore', ['missing/runtime/ConcurrencyMore.swift', 'missing/runtime/JobPriority.swift'], 'Swift', ['-Xfrontend', '-enable-builtin-module']),
    ('EncoreIntentMore', folder('intents'), 'AppIntents', []),
    ('EncoreFoundationSeam', folder('modern/swift/Foundation'), 'Foundation', []),
    ('UIKitSeam', ['missing/uikit/UIKitSwift.swift'], 'UIKit', ['-import-objc-header', str(SHIMS / 'missing/uikit/UIKitSeam.h'), '-I', str(OUT)]),
    ('EncoreUIKitStates', ['missing/uikit/EmptyStates.swift', 'missing/uikit/ImageEffects.swift'], 'UIKit', []),
    ('PhotosSeam', ['missing/uikit/PhotosAdditions.swift'], 'Photos', ['-import-objc-header', str(SHIMS / 'missing/uikit/PhotosSeam.h')]),
    *(('Encore' + n, ['missing/small/%s.swift' % n], abi, []) for n, abi in (
        ('Dispatch', 'Dispatch'), ('CoreML', 'CoreML'), ('VisionKit', 'VisionKit'),
        ('CoreTransferable', 'CoreTransferable'), ('Codable', 'Swift'), ('WebKitProxies', 'WebKit'),
        ('PassKitLater', 'PassKit'), ('FileTypes', 'UniformTypeIdentifiers'),
        ('ShazamKit', 'ShazamKit'), ('Contacts', 'Contacts'),
    )),
]

# C/ObjC/汇编源：相比 ios17，剔除 SwiftDataSystem.c / ExceptionPorts17.c，补入 Older16/JailbreakHiding/SymbolTransforms/WeakReferences/Encore15
CSOURCES = [
    'mobile/LocalAuthPolicy.m', 'mobile/ControlTaps.m', 'mobile/SymbolNames.m',
    'mobile/SymbolTransforms.m', 'mobile/ImageAsset.m', 'mobile/NewerInitializers.m',
    'mobile/ExecutorCheck.c', 'mobile/HookNotice.c', 'mobile/JailbreakHiding.m',
    'mobile/SceneIdentifier.m', 'mobile/DataSourceInvalidation.m', 'mobile/WeakReferences.c',
    'mobile/CustomStyle.c', 'mobile/Screen.m', 'mobile/WidgetMargins.c', 'subviews/Traits.c',
    'mobile/Graph.c', 'mobile/HostingNudge.m',
    '../tweak/ios15/compat/Encore15.m',
    '../tweak/ios15/compat/WeakFix15.c',
    '../tweak/ios17/compat/System26.m',
    'mobile/TaskLocalValues.c', 'mobile/BNNSGraph.c', 'mobile/MetalVersions.m',
    'mobile/RetargetMetallib.cpp', 'mobile/HostHitTest.m', 'mobile/SystemGesture.c',
    'missing/swiftui/Popover.c', 'missing/swiftui/Popover.s',
    '../tweak/ios17/compat/Period17.c', 'mobile/NewerSystem.c',
    'missing/runtime/TaskEntries.c', 'missing/runtime/DeinitOnExecutor.c', 'missing/runtime/StartOnMainActor.c',
    '../tweak/ios17/compat/Glyph17.m', '../tweak/ios17/compat/WebCredentials17.m',
    'missing/small/ToolPicker.m', 'mobile/AsyncIteratorThunk.s', 'mobile/AsyncIteratorThunkSize.c',
    '../tweak/ios17/compat/AssociatedWitness17.c', 'mobile/NewerConstants.m', 'mobile/NewerFunctions.m',
    'mobile/MissingFunctions.c', 'mobile/MissingFunctionThunks.s', 'mobile/MissingData.c', 'mobile/MissingClasses.m',
    'missing/frameworks/Smaller.c', 'missing/runtime/Descriptors.s', 'missing/runtime/SmallEntries.s', 'runtime/compat.c',
    '../tweak/ios15/compat/ObjcRetainRelease15.s',
    '../tweak/ios15/compat/ArrayCopy15.s',
    'missing/uikit/UIKitClasses.m', 'missing/uikit/ServiceClasses.m', 'missing/uikit/AVClasses.m',
    'mobile/HealthTypes.m', 'missing/frameworks/VisionBridge.m', 'missing/runtime/ExecutorWitness.c',
    'mobile/OSVersion.m', 'mobile/UIKitSelectors.m', 'mobile/AppSelectorGaps.m',
    'older16/Immortal.c', 'older16/RetainRelease.s',
    '../tweak/ios17/compat/WebCallback.m', 'missing/uikit/Traits.m', 'mobile/TraitObserver.m',
    '../tweak/ios17/compat/SearchTab17.m', '../tweak/ios17/compat/Resolvers17.s',
    '../tweak/ios17/compat/StaticArrays17.c', '../tweak/ios17/compat/Descriptors17.s',
    '../tweak/ios17/compat/Finance17.c',
    '../tweak/ios17/compat/Encore17.c',
]

FORCED = [
    '_swift_getAssociatedTypeWitness', '_swift_getAssociatedConformanceWitness',
    '_swift_getTypeByMangledNameInContext', '_swift_getTypeByMangledNameInContextInMetadataState',
    '_$sSa10FoundationE19_bridgeToObjectiveCSo7NSArrayCyF',
    '__swiftImmortalRefCount',
    '__ZNSt3__122__libcpp_verbose_abortEPKcz',
    '__ZNSt3__18to_charsEPcS0_dNS_12chars_formatEi',
    '_swift_task_currentPriority',
    '_swift_task_isCancelledWithFlags',
    '_objc_claimAutoreleasedReturnValue',
    *(f'_objc_{fn}_x{reg}' for fn in ('retain', 'release')
      for reg in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28)),
    '_HKQuantityTypeIdentifierRunningGroundContactTime',
    '_HKQuantityTypeIdentifierRunningPower',
    '_HKQuantityTypeIdentifierRunningSpeed',
    '_HKQuantityTypeIdentifierRunningStrideLength',
    '_HKQuantityTypeIdentifierRunningVerticalOscillation',
    '_HKQuantityTypeIdentifierUnderwaterDepth',
    '_HKQuantityTypeIdentifierWaterTemperature',
]
FORCED += [l.split()[0] for l in (SHIMS / 'mobile/forced.txt').read_text().splitlines() if l.startswith('_$s7SwiftUI3TabV')]

REPLACED = {
    '_$s7SwiftUI4ViewPAAE25encoreHighPriorityGesture_9includingQrqd___AA0G4MaskVtAA0G0Rd__lF' + end:
    '_$s7SwiftUI4ViewPAAE19highPriorityGesture_9includingQrqd___AA0F4MaskVtAA0F0Rd__lF' + end
    for end in ('', 'QOMQ')
}
OWN = [
    '_swift_task_isCurrentExecutor', '_swift_task_localValuePush', '_swift_task_localValuePop',
    '_$ss9TaskLocalC9withValue_9operation4file4lineqd__x_qd__yKXESSSutKlF',
    '_$ss9TaskLocalC9withValue_9operation4file4lineqd__x_qd__yYaKXESSSutYaKlF',
    '_$ss9TaskLocalC9withValue_9operation4file4lineqd__x_qd__yYaKXESSSutYaKlFTu',
    '_$s7SwiftUI5LabelVA2A4TextVRszAA5ImageVRs_rlE_06systemE0ACyAeGGAA18LocalizedStringKeyV_SStcfC',
    '_$s7SwiftUI5LabelVA2A4TextVRszAA5ImageVRs_rlE_06systemE0ACyAeGGqd___SStcSyRd__lufC',
    '_$encoreImageSystemName', '_$encoreImageSystemVariable',
]
STANDINS = ['_encore_async_stub', '_encore_async_fp_stub']


def defined_names(path):
    lines = [l.split() for l in subprocess.check_output(['nm', '-g', str(path)], text=True).splitlines()]
    return [w[2] if len(w[0]) == 16 else w[1] for w in lines if len(w) > 1 and w[0] != 'U' and (len(w[0]) == 16 or w[0] == 'I')]


def enumerated(run, objects):
    plain = REF.parent / 'swift-plain'
    home = plain / 'Swift.swiftmodule'
    home.mkdir(parents=True, exist_ok=True)
    swiftmod = Path(mac_sdk.SDK) / 'usr/lib/swift/Swift.swiftmodule'
    candidates = [
        swiftmod / 'arm64e-apple-ios-macabi.swiftinterface',
        swiftmod / 'arm64-apple-ios-macabi.swiftinterface',
        *sorted(swiftmod.glob('arm64*-apple-ios-macabi.swiftinterface')),
        *sorted((Path(mac_sdk.SDK) / 'System/iOSSupport/usr/lib/swift/Swift.swiftmodule').glob('arm64*-apple-ios-macabi.swiftinterface')),
    ]
    source = next((p for p in candidates if p.exists()), None)
    if source is None:
        return 'Enumerated26', 0, ''
    text, times = re.subn(
        r'(?m)^extension Swift(?:\.|::)EnumeratedSequence(?: : Swift(?:\.|::)(?:Bidirectional|RandomAccess)?Collection|\.(?:Swift::)?Index)\b[^\n]*\{(?:\n(?!\}).*)*\n\}$',
        '', source.read_text(),
    )
    if times < 4:
        return 'Enumerated26', 0, ''
    if not (home / source.name).exists() or (home / source.name).read_text() != text:
        (home / source.name).write_text(text)
    objects['Enumerated26'] = OUT / 'Enumerated26.o'
    return run('Enumerated26', [
        *SWIFT, '-I', plain, '-module-cache-path', plain / 'cache',
        '-Xfrontend', '-disable-implicit-concurrency-module-import',
        '-module-name', 'EncoreEnumerated', '-Xfrontend', '-module-abi-name', '-Xfrontend', 'Swift',
        '-emit-object', IOS17 / 'compat/Enumerated26.swift', '-o', objects['Enumerated26'],
    ])


def swift_runtime_extras(run, objects):
    """编译 VariadicGenerics.cpp (parameter packs)、ClassNames.cpp、PackNames17 与 TypeNameDecoder。"""
    swift = SWIFT_SOURCES.parents[2]
    cxx = [
        'clang++', '-std=c++17', '-O2', '-w', '-fno-exceptions', '-fno-rtti',
        '-target', TARGET, *mac_sdk.CLANG, '-DNDEBUG', '-DENCORE_SYSTEM=15',
        '-fvisibility=hidden', '-fvisibility-inlines-hidden',
        '-ffile-prefix-map=%s/=' % ROOT,
        '-DSWIFT_INLINE_NAMESPACE=__encore', '-DSWIFT_RUNTIME_STDLIB_INTERNAL',
        '-DSWIFT_TARGET_LIBRARY_NAME=swiftRuntimeCore', '-D__SWIFT_CURRENT_DYLIB=swiftCore',
        '-I', ROOT / 'scripts/modern/swiftrt/proto/gen',
        *(a for f in ('include', 'stdlib/public/SwiftShims', 'stdlib/public/runtime', 'stdlib/include') for a in ('-I', swift / f)),
        '-c',
    ]
    proto = ROOT / 'scripts/modern/swiftrt/proto'
    support = swift / 'stdlib/public/LLVMSupport'
    demangling = swift / 'lib/Demangling'

    # 1. VariadicGenerics.cpp & ClassNames.cpp
    for stem, src in [('VariadicGenerics', SHIMS / 'missing/runtime/VariadicGenerics.cpp'),
                      ('ClassNames', SHIMS / 'missing/runtime/ClassNames.cpp')]:
        out = OUT / (stem + '.o')
        name, code, error = run(stem, [*cxx, src, '-o', out])
        if code:
            return name, code, error
        objects[stem] = out

    # 2. PackNames17 与 TypeNameDecoder 分别独立 ld -r（避免共享 demangler 或内部符号冲突）
    dem_common = [
        *(support / (n + '.cpp') for n in ('SmallVector', 'ErrorHandling')),
        *(demangling / (n + '.cpp') for n in (
            'Demangler', 'ManglingUtils', 'Punycode', 'Remangler', 'OldRemangler',
            'NodeDumper', 'NodePrinter', 'DemanglingErrorHandling', 'CrashReporter',
        )),
    ]
    common_parts = []
    for src in dem_common:
        part = OUT / ('dem_%s.part' % src.stem)
        name, code, error = run('Demangler/' + src.stem, [*cxx, src, '-o', part])
        if code:
            return name, code, error
        common_parts.append(part)

    # 2a. PackNames17.o
    pn_part = OUT / 'rt_PackNames17.part'
    name, code, error = run('PackNames17', [*cxx, IOS17 / 'compat/PackNames17.cpp', '-o', pn_part])
    if code:
        return name, code, error
    pn_out = OUT / 'PackNames17.o'
    name, code, error = run('PackNames17-ld', [
        'ld', '-r', '-arch', 'arm64', '-exported_symbol', '_encore_pack_conformances',
        pn_part, *common_parts, '-o', pn_out,
    ])
    if code:
        return name, code, error
    objects['PackNames17'] = pn_out

    # 2b. TypeNameDecoder.o（需定义 encore_resolve_type_name=encore_decode_type_name）
    dec_parts = []
    for src in (proto / 'lookup.cpp', proto / 'conformances.cpp'):
        part = OUT / ('rt_%s.part' % src.stem)
        name, code, error = run('TypeDecoder/' + src.stem, [*cxx, '-Dencore_resolve_type_name=encore_decode_type_name', src, '-o', part])
        if code:
            return name, code, error
        dec_parts.append(part)
    dec_out = OUT / 'TypeNameDecoder.o'
    name, code, error = run('TypeNameDecoder-ld', [
        'ld', '-r', '-arch', 'arm64',
        '-exported_symbol', '_encore_decode_type_name',
        '-exported_symbol', '_encore_opaque_argument',
        *dec_parts, *common_parts, '-o', dec_out,
    ])
    if code:
        return name, code, error
    objects['TypeNameDecoder'] = dec_out
    return 'SwiftRTExtras', 0, ''


def compile_observation_and_swiftdata(run, objects):
    """编译 iOS 15 完整缺失的 Observation 与 SwiftData 模块。"""
    # Observation（同时输出 Observation.swiftmodule 供 Bindable / SwiftUIExt 编译）
    obs_out = OUT / 'Observation.o'
    obs_mod = OUT / 'Observation.swiftmodule'
    obs_files = sorted((SHIMS / 'observation').glob('*.swift'))
    name, code, err = run('Observation', [
        *SWIFT, '-DENCORE_MOBILE', '-module-name', 'Observation', '-emit-module', '-emit-module-path', obs_mod,
        '-emit-object', *obs_files, '-o', obs_out,
    ])
    if code:
        return name, code, err
    objects['Observation'] = obs_out

    # Bindable (EncoreBindingSupport + EncoreSwiftUIBridgeImpl + SwiftUI.Bindable)
    bs_out = OUT / 'EncoreBindingSupport.o'
    bs_mod = OUT / 'EncoreBindingSupport.swiftmodule'
    name, code, err = run('EncoreBindingSupport', [
        *SWIFT, '-module-name', 'EncoreBindingSupport', '-emit-module', '-emit-module-path', bs_mod,
        '-emit-object', SHIMS / 'baseline/swiftui_shim/support/support.swift', '-o', bs_out,
    ])
    if code:
        print('WARN EncoreBindingSupport:', err[:600])
    else:
        objects['EncoreBindingSupport'] = bs_out
        bi_out = OUT / 'EncoreSwiftUIBridgeImpl.o'
        _, c_bi, e_bi = run('EncoreSwiftUIBridgeImpl', [
            *SWIFT, '-module-name', 'EncoreSwiftUIBridgeImpl',
            '-emit-object', SHIMS / 'baseline/swiftui_shim/impl/bridge.swift', '-o', bi_out,
        ])
        if c_bi:
            print('WARN EncoreSwiftUIBridgeImpl:', e_bi[:600])
        else:
            objects['EncoreSwiftUIBridgeImpl'] = bi_out
        bd_out = OUT / 'EncoreBindable.o'
        _, c_bd, e_bd = run('EncoreBindable', [
            *SWIFT, '-I', OUT, '-module-name', 'EncoreBindable', '-Xfrontend', '-module-abi-name', '-Xfrontend', 'SwiftUI',
            '-emit-object', SHIMS / 'baseline/swiftui_shim/swiftui.swift', '-o', bd_out,
        ])
        if c_bd:
            print('WARN EncoreBindable:', e_bd[:600])
        else:
            objects['EncoreBindable'] = bd_out

    # EncoreSwiftUIExt (onChange(of:initial:), View.environment(Observable), Environment(Observable.self))
    ext_src = (SHIMS / 'extensions/ext.swift').read_text()
    ext_src = re.sub(r'(?s)\s*@_silgen_name\("\$s7SwiftUI4ViewPAAE19focusEffectDisabledyQrSbF"\).*?return self\s*\}', '', ext_src)
    ext_src = ext_src.replace('let own = values.ownSceneSession()?.scene', 'let own: UIScene? = nil')
    ext_src = re.sub(r'(?s)private extension EnvironmentValues \{\s*@_silgen_name\("\$s7SwiftUI17EnvironmentValuesV12sceneSession.*?\}', '', ext_src)
    ext_file = OUT / 'ext15.swift'
    ext_file.write_text(ext_src)
    ext_out = OUT / 'EncoreSwiftUIExt.o'
    _, c_ext, e_ext = run('EncoreSwiftUIExt', [
        *SWIFT, '-I', OUT, '-DENCORE_MOBILE', '-module-name', 'EncoreSwiftUIExt',
        '-emit-object', ext_file, '-o', ext_out,
    ])
    if c_ext:
        print('WARN EncoreSwiftUIExt:', e_ext[:600])
    else:
        objects['EncoreSwiftUIExt'] = ext_out

    # SwiftData + _SwiftData_SwiftUI（加 -enable-testing 供 Query.swift 的 @testable import SwiftData 使用）
    sd_dir = SHIMS / 'swiftdata'
    sd_out = OUT / 'SwiftData.o'
    sd_mod = OUT / 'SwiftData.swiftmodule'
    name, code, err = run('SwiftData', [
        *SWIFT, '-enable-testing', '-module-name', 'SwiftData', '-emit-module', '-emit-module-path', sd_mod,
        '-emit-object', *sorted(sd_dir.glob('*.swift')), '-o', sd_out,
    ])
    if code:
        return name, code, err
    objects['SwiftData'] = sd_out

    sdui_out = OUT / 'SwiftDataUI.o'
    sdui_files = sorted((sd_dir / 'swiftui').glob('*.swift'))
    if sdui_files:
        name, code, err = run('SwiftDataUI', [
            *SWIFT, '-I', OUT, '-module-name', '_SwiftData_SwiftUI',
            '-emit-object', *sdui_files, '-o', sdui_out,
        ])
        if code:
            print('WARN SwiftDataUI:', err[:600])
        else:
            objects['SwiftDataUI'] = sdui_out
    return 'Obs+SwiftData', 0, ''


def build_companion_dylibs(run, have15):
    """构建 iOS 15 所需的全部 7 个伴随动态库（全部 minOS=15.0）。"""
    tbds = REF / 'tbds'
    darwin = tbds / 'libswiftDarwin.dylib.tbd'
    libsys = tbds / 'libSystem.B.dylib.tbd'
    main_lib = OUT / 'EncoreApps15.dylib'
    code = 0

    # 1. libswift_errno / libswift_stdio / libswift_signal
    _, empty_c, err = run('empty', ['clang', '-target', f'arm64-apple-ios{MIN_IOS}', '-x', 'c', '-c', '/dev/null', '-o', OUT / 'empty.o'])
    if empty_c:
        sys.exit(err)
    for leaf in ('libswift_errno', 'libswift_stdio', 'libswift_signal'):
        _, c2, err2 = run(leaf, [
            'xcrun', 'ld', '-dylib', '-arch', 'arm64', '-platform_version', 'ios', MIN_IOS, mac_sdk.SDK_VERSION,
            OUT / 'empty.o', '-o', OUT / (leaf + '.dylib'),
            '-install_name', f'/usr/lib/swift/{leaf}.dylib',
            '-reexport_library', darwin, libsys,
        ])
        if c2:
            print('LINK FAILED', leaf, err2[-600:])
            code = code or c2

    # 2. 统一从 EncoreApps15.dylib 重导出 Observation / Synchronization / ImagePlayground / ContactProvider
    # 优势：零重复 Swift 类型元数据、无 18.6 同名 tbd 自链冲突、并自动复用 EncoreApps15 的弱链接与符号补丁
    main_exports = defined_names(main_lib)
    obs_anchor = OUT / 'obs_anchor.o'
    _, c_anc, err_anc = run('obs_anchor', ['clang', '-target', f'arm64-apple-ios{MIN_IOS}', '-O2', '-nostdinc', '-c', SHIMS / 'observation/Anchor.c', '-o', obs_anchor])
    if c_anc:
        print('COMPILE FAILED obs_anchor:', err_anc)
        return 1

    reexport_specs = [
        ('libswiftObservation.dylib', '/usr/lib/swift/libswiftObservation.dylib', ('_$s11Observation',)),
        ('libswiftSynchronization.dylib', '/usr/lib/swift/libswiftSynchronization.dylib', ('_$s15Synchronization', '_$sS', '_$ss')),
        ('ImagePlayground', '/System/Library/Frameworks/ImagePlayground.framework/ImagePlayground', ('_$s15ImagePlayground',)),
        ('ContactProvider', '/System/Library/Frameworks/ContactProvider.framework/ContactProvider', ('_$s15ContactProvider',)),
    ]
    for out_name, install_name, prefixes in reexport_specs:
        if out_name == 'libswiftSynchronization.dylib':
            syms = sorted(s for s in main_exports if '15Synchronization' in s)
        elif out_name == 'ImagePlayground':
            syms = sorted(s for s in main_exports if '15ImagePlayground' in s)
        elif out_name == 'ContactProvider':
            syms = sorted(s for s in main_exports if '15ContactProvider' in s)
        else:
            syms = sorted(s for s in main_exports if s.startswith(prefixes))
        sym_list = OUT / (out_name + '.exports.txt')
        sym_list.write_text('\n'.join(syms) + '\n')
        cmd = [
            'xcrun', 'ld', '-dylib', '-arch', 'arm64', '-platform_version', 'ios', MIN_IOS, mac_sdk.SDK_VERSION,
            '-install_name', install_name,
            '-compatibility_version', '1.0', '-current_version', '1.0',
            obs_anchor, main_lib, libsys, '-o', OUT / out_name,
        ]
        if syms:
            cmd[cmd.index(obs_anchor):cmd.index(obs_anchor)] = ['-reexported_symbols_list', sym_list]
        _, c_re, err_re = run(out_name, cmd)
        if c_re:
            print(f'LINK FAILED {out_name}:', err_re[-800:])
            code = 1
        else:
            print(f'[ios15] {out_name}: {len(syms)} re-exports')

    return code


def find_unsafe_witness_tables(dylib_path: Path, have15: set[str]) -> dict[str, list[str]]:
    """扫描最终 dylib 中 encore_fill_listed_tables 的非泛型 witness table，
    追踪其 accessor(0) 与 SingletonMetadataInitialization (*Mr) 的 3 层调用图，
    找出在 iOS 15.6.1 上会调用缺失 weak import（NULL 跳转致 SIGSEGV）的危险表。"""
    b = dylib_path.read_bytes()
    if len(b) < 32 or struct.unpack_from('<I', b, 0)[0] != 0xFEEDFACF:
        return {}
    off = 32
    dylibs = []
    symtab = dysymtab = stubs_sec = got_sec = func_starts_cmd = None
    for _ in range(struct.unpack_from('<I', b, 16)[0]):
        cmd, sz = struct.unpack_from('<II', b, off)
        if cmd in (0xC, 0x80000018, 0x8000001F, 0x80000023):
            so = struct.unpack_from('<I', b, off + 8)[0]
            dylibs.append(b[off + so:off + sz].split(b'\x00', 1)[0].decode())
        elif cmd == 0x2:
            symtab = struct.unpack_from('<IIII', b, off + 8)
        elif cmd == 0xB:
            dysymtab = struct.unpack_from('<18I', b, off + 8)
        elif cmd == 0x26:
            func_starts_cmd = struct.unpack_from('<II', b, off + 8)
        elif cmd == 0x19:
            nsects = struct.unpack_from('<I', b, off + 64)[0]
            for s in range(nsects):
                so = off + 72 + s * 80
                sn = b[so:so + 16].split(b'\x00', 1)[0].decode()
                addr, size, foff, _align, _reloff, _nreloc, _flags, res1, res2 = struct.unpack_from('<QQIIIIIII', b, so + 32)
                if sn == '__stubs':
                    stubs_sec = (addr, size, foff, res1, res2)
                elif sn == '__got':
                    got_sec = (addr, size, foff, res1)
        off += sz
    if not (symtab and dysymtab and stubs_sec and got_sec and func_starts_cmd):
        return {}

    symoff, nsyms, stroff, _strsize = symtab
    ind_off = dysymtab[12]

    def sym_info(idx):
        n_strx, _n_type, _n_sect, n_desc, _n_value = struct.unpack_from('<IBBHQ', b, symoff + idx * 16)
        end = b.index(b'\x00', stroff + n_strx)
        name = b[stroff + n_strx:end].decode('utf-8', 'replace')
        ord_ = (n_desc >> 8) & 0xFF
        lib = dylibs[ord_ - 1] if 0 < ord_ <= len(dylibs) else ''
        return name, bool(n_desc & 0x40), lib

    got_map = {}
    for i in range(got_sec[1] // 8):
        sidx, = struct.unpack_from('<I', b, ind_off + (got_sec[3] + i) * 4)
        if sidx < nsyms:
            got_map[got_sec[0] + i * 8] = sym_info(sidx)

    stub_map = {}
    for i in range(stubs_sec[1] // stubs_sec[4]):
        sidx, = struct.unpack_from('<I', b, ind_off + (stubs_sec[3] + i) * 4)
        if sidx < nsyms:
            stub_map[stubs_sec[0] + i * stubs_sec[4]] = sym_info(sidx)

    addr2sym = {}
    fn_start = None
    for i in range(nsyms):
        n_strx, n_type, _n_sect, _n_desc, n_value = struct.unpack_from('<IBBHQ', b, symoff + i * 16)
        if n_value and (n_type & 0x0E) == 0x0E:
            end = b.index(b'\x00', stroff + n_strx)
            name = b[stroff + n_strx:end].decode('utf-8', 'replace')
            addr2sym.setdefault(n_value, []).append(name)
            if name == '_encore_fill_listed_tables':
                fn_start = n_value
    if fn_start is None:
        return {}

    func_starts = []
    p, end_p, addr = func_starts_cmd[0], func_starts_cmd[0] + func_starts_cmd[1], 0
    while p < end_p:
        v = sh = 0
        while p < end_p:
            byte = b[p]
            p += 1
            v |= (byte & 0x7F) << sh
            sh += 7
            if not (byte & 0x80):
                break
        if v == 0:
            break
        addr += v
        func_starts.append(addr)
    text_ends = {s: (func_starts[i + 1] if i + 1 < len(func_starts) else stubs_sec[0]) for i, s in enumerate(func_starts)}
    if fn_start not in text_ends:
        return {}

    def relptr(at_addr):
        rel, = struct.unpack_from('<i', b, at_addr)
        return (at_addr + rel) if rel else 0

    def scan_bfs(entries, max_depth=3):
        visited = set()
        queue = [(a, 0) for a in entries if a]
        ext_refs = set()
        while queue:
            fn, depth = queue.pop()
            if fn in visited or fn >= stubs_sec[0] or fn not in text_ends:
                continue
            visited.add(fn)
            adrp = {}
            for pc in range(fn, text_ends[fn], 4):
                insn, = struct.unpack_from('<I', b, pc)
                if (insn & 0x9F000000) == 0x90000000:
                    rd = insn & 31
                    imm = (((insn >> 5) & 0x7FFFF) << 2) | ((insn >> 29) & 3)
                    if imm & (1 << 20):
                        imm -= (1 << 21)
                    adrp[rd] = (pc & ~0xFFF) + (imm << 12)
                elif (insn & 0xFFC00000) == 0xF9400000:
                    rn = (insn >> 5) & 31
                    ea = adrp.get(rn, 0) + ((insn >> 10) & 0xFFF) * 8
                    if ea in got_map:
                        ext_refs.add(got_map[ea])
                elif (insn & 0xFC000000) in (0x94000000, 0x14000000):
                    imm = insn & 0x03FFFFFF
                    if imm & 0x02000000:
                        imm -= 0x04000000
                    tgt = pc + imm * 4
                    if tgt in stub_map:
                        ext_refs.add(stub_map[tgt])
                    elif depth < max_depth and tgt in text_ends and tgt not in visited:
                        queue.append((tgt, depth + 1))
        return ext_refs

    unsafe = {}
    adrp = {}
    cur_x0 = cur_x1 = None
    for pc in range(fn_start, text_ends[fn_start], 4):
        insn, = struct.unpack_from('<I', b, pc)
        if (insn & 0x9F000000) == 0x90000000:
            rd = insn & 31
            imm = (((insn >> 5) & 0x7FFFF) << 2) | ((insn >> 29) & 3)
            if imm & (1 << 20):
                imm -= (1 << 21)
            adrp[rd] = (pc & ~0xFFF) + (imm << 12)
        elif (insn & 0xFF800000) == 0x91000000:
            rd, rn = insn & 31, (insn >> 5) & 31
            ea = adrp.get(rn, 0) + ((insn >> 10) & 0xFFF)
            if rd == 0:
                cur_x0 = ea
            elif rd == 1:
                cur_x1 = ea
        elif (insn & 0xFC000000) == 0x94000000:
            if cur_x1 not in addr2sym or cur_x0 not in addr2sym:
                continue
            wp = addr2sym[cur_x0][0]
            _proto_rel, type_rel, _wt_rel, flags = struct.unpack_from('<iiiI', b, cur_x1)
            kind = (flags >> 3) & 7
            if kind == 0 and type_rel:
                taddr = cur_x1 + 4 + type_rel
                tflags, = struct.unpack_from('<I', b, taddr)
                if not (tflags & 0x80):
                    tkind = tflags & 0x1F
                    meta_init = (tflags >> 16) & 0x3
                    entries = [relptr(taddr + 12)]
                    if meta_init == 1 and tkind in (17, 18):
                        entries.append(relptr(taddr + 28 + 8))
                    refs = scan_bfs(entries)
                    missing = sorted(f'{s} [{lib}]' for s, w, lib in refs if w and s not in have15)
                    if missing:
                        unsafe[wp] = missing
    return unsafe


def verify_outputs(have15: set[str]) -> int:
    """硬核门禁：校验全部 8 个产物的 minOS==15.0、非 weak 依赖库与非 weak 外部符号均真实存在于 iOS 15.6.1。"""
    cache_images = set((REF / 'tbds/_cache_images.txt').read_text().splitlines())
    own_libs = {
        '/usr/lib/EncoreApps16.dylib',
        '@loader_path/EncoreApps16.dylib',
    }
    own_exports = set(defined_names(OUT / 'EncoreApps15.dylib'))
    all_available = have15 | own_exports
    targets = [
        'EncoreApps15.dylib', 'libswiftObservation.dylib', 'libswiftSynchronization.dylib',
        'libswift_errno.dylib', 'libswift_stdio.dylib', 'libswift_signal.dylib',
        'ImagePlayground', 'ContactProvider',
    ]
    failed = 0
    for name in targets:
        path = OUT / name
        if not path.is_file():
            print(f'GATE FAIL: missing {name}')
            failed += 1
            continue
        # 1. minOS == 15.0
        otool_l = subprocess.check_output(['otool', '-l', str(path)], text=True)
        if not re.search(r'platform\s+(?:2|IOS)\s+minos\s+15\.0\b', otool_l):
            print(f'GATE FAIL: {name} minos is not iOS 15.0')
            failed += 1
        # 2. 非 weak LC_LOAD_DYLIB 检查
        cur_cmd = None
        for line in otool_l.splitlines():
            s = line.strip()
            if s.startswith('cmd '):
                cur_cmd = s.split()[1]
            elif cur_cmd == 'LC_LOAD_DYLIB' and s.startswith('name '):
                dep = s.split()[1]
                if dep not in cache_images and dep not in own_libs:
                    print(f'GATE FAIL: {name} has non-weak missing dylib on iOS 15.6.1: {dep}')
                    failed += 1
        # 3. 非 weak undefined external 符号检查
        nm_out = subprocess.check_output(['nm', '-mu', str(path)], text=True)
        missing_syms = []
        for line in nm_out.splitlines():
            if 'weak external' in line or 'weak private' in line:
                continue
            if 'undefined' not in line:
                continue
            m = re.search(r'\)\s+(?:non-external\s+|external\s+)?(\S+)\s+\(from\s+([^)]+)\)', line)
            if not m:
                continue
            sym, from_lib = m.group(1), m.group(2)
            if from_lib == 'EncoreApps16':
                if sym not in own_exports:
                    missing_syms.append((sym, from_lib))
            elif sym not in all_available:
                missing_syms.append((sym, from_lib))
        if missing_syms:
            print(f'GATE FAIL: {name} has {len(missing_syms)} non-weak undefined symbols absent on iOS 15.6.1:')
            for sym, lib in missing_syms[:30]:
                print(f'   {sym} (from {lib})')
            failed += 1
        elif name == 'EncoreApps15.dylib':
            unsafe_wt = find_unsafe_witness_tables(path, have15)
            if unsafe_wt:
                print(f'GATE FAIL: {name} has {len(unsafe_wt)} unsafe constructor witness tables calling absent weak imports:')
                for wp, miss in sorted(unsafe_wt.items()):
                    print(f'   {wp} -> {", ".join(miss)}')
                failed += 1
            else:
                print(f'GATE PASS: {name} (iOS 15.0, 0 absent non-weak imports, 0 unsafe ctor witness tables)')
        else:
            print(f'GATE PASS: {name} (iOS 15.0, 0 absent non-weak imports)')
    return 1 if failed else 0


def generate_newer_selectors_15(out_path: Path):
    """生成 iOS 15 专属 NewerSelectors15.inc：覆盖 iOS 16.0 ~ 18.x 所有框架新增 ObjC selector（严格 ASCII 排序供 bsearch）。"""
    avail_re = re.compile(r'(?:API_AVAILABLE|NS_AVAILABLE_IOS|API_DEPRECATED(?:_WITH_REPLACEMENT)?|PK_API_AVAILABLE|WK_API_AVAILABLE)\s*\(.*?\bios\s*\(\s*(\d+)(?:\.(\d+))?')
    level_re = re.compile(r'\b(?:NS|CF|API|UI)_\w*AVAILABLE_IOS\((\d+)[_.](\d+)\)')
    macro_re = re.compile(r'\b(?:[A-Z][A-Z0-9_]{3,}|__\w+__|__attribute__)\s*(\()?')
    valid_sel = re.compile(r'^[A-Za-z_][A-Za-z0-9_:]*$')
    skip_prefix = ('init', '__', 'dealloc', 'copy', 'mutableCopy', 'retain', 'release', 'autorelease')

    def get_ver(text):
        m = avail_re.search(text) or level_re.search(text)
        return (int(m[1]), int(m[2] or 0)) if m else None

    def strip_attrs(text):
        out, i = [], 0
        while True:
            m = macro_re.search(text, i)
            if not m:
                return ''.join(out) + text[i:]
            out.append(text[i:m.start()])
            i = m.end()
            if m[1]:
                depth = 1
                while i < len(text) and depth:
                    depth += {'(': 1, ')': -1}.get(text[i], 0)
                    i += 1

    def scan_header(header: Path):
        raw = header.read_text(errors='replace')
        if 'ios(1' not in raw and '_IOS(1' not in raw:
            return
        text = re.sub(r'/\*.*?\*/', ' ', raw, flags=re.S)
        text = re.sub(r'//[^\n]*', '', text)
        for block in re.finditer(r'(?P<before>[^;}]{0,600}?)@(?:interface|protocol)\s+(?P<head>[^\n{;]*)(?P<body>.*?)@end', text, re.S):
            category = '(' in block['head'].split('<')[0]
            whole = get_ver(block['before'].split('@end')[-1] + ' ' + block['head']) if category else None
            for item in re.finditer(r'(?:^|[;\n])\s*((?:[-+]\s*\(|@property).*?);', block['body'], re.S):
                decl = item[1]
                v = get_ver(decl) or whole
                if not (v and (16, 0) <= v < (19, 0)):
                    continue
                plain = ' '.join(strip_attrs(decl).split())
                if plain.startswith('@property'):
                    m = re.match(r'@property\s*(?:\(([^)]*)\))?\s*(.*)$', plain)
                    if not m:
                        continue
                    options, rest = m[1] or '', m[2]
                    blk = re.search(r'\(\s*\^\s*(?:_?\w+\s+)*(\w+)\s*\)', rest)
                    name = blk[1] if blk else (re.findall(r'(\w+)\s*$', rest) or [None])[0]
                    if not name:
                        continue
                    getter = re.search(r'getter\s*=\s*(\w+)', options)
                    yield getter[1] if getter else name
                    if 'readonly' not in options:
                        setter = re.search(r'setter\s*=\s*([\w:]+)', options)
                        yield setter[1] if setter else 'set%s%s:' % (name[0].upper(), name[1:])
                elif '(' in plain:
                    rest = plain[plain.index('('):]
                    depth = i = 0
                    while i < len(rest):
                        depth += {'(': 1, ')': -1}.get(rest[i], 0)
                        i += 1
                        if not depth:
                            break
                    rest = rest[i:]
                    flat, depth = '', 0
                    for ch in rest:
                        if ch == '(':
                            depth += 1
                        if not depth:
                            flat += ch
                        if ch == ')':
                            depth -= 1
                    parts = re.findall(r'(\w+)?\s*:', flat)
                    if parts:
                        yield ''.join((p or '') + ':' for p in parts)
                    else:
                        m = re.match(r'\s*(\w+)', flat)
                        if m:
                            yield m[1]

    # 基准合并已有 NewerSelectors.inc + AppSelectorGaps.inc
    found = set()
    for inc in (SHIMS / 'mobile/NewerSelectors.inc', SHIMS / 'mobile/AppSelectorGaps.inc'):
        if inc.exists():
            found |= set(re.findall(r'"([^"]+)"', inc.read_text()))

    sdk_root = Path(mac_sdk.SDK)
    folders = [
        sdk_root / 'System/iOSSupport/System/Library/Frameworks',
        sdk_root / 'System/Library/Frameworks',
        sdk_root / 'System/Cryptexes/OS/System/Library/Frameworks',
    ]
    for xcode in sorted(Path('/Applications').glob('Xcode*.app')):
        ios_fw = xcode / 'Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks'
        if ios_fw.exists():
            folders.append(ios_fw)
            break
    added = set()
    for folder in folders:
        if not folder.exists():
            continue
        for header in folder.rglob('*.h'):
            if any(p in header.parts for p in ('Matter.framework', 'AppKit.framework', 'Kernel.framework')):
                continue
            for sel in scan_header(header):
                if sel and valid_sel.match(sel) and not sel.startswith(skip_prefix):
                    added.add(sel)
    all_sels = sorted((found | added), key=lambda s: s.encode('utf-8'))
    out_path.write_text(
        '// Auto-generated for iOS 15: methods added in iOS 16.0 to 18.x, sorted.\n'
        + ''.join(f'    "{s}",\n' for s in all_sels)
    )
    print(f'[ios15] NewerSelectors15.inc: {len(all_sels)} selectors (+{len(added - found)} from iOS 16.0)')


def main():
    if not SWIFT_SOURCES.exists():
        sys.exit('no sources of Swift: run scripts/modern/swiftrt/fetch_sources.sh')
    wanted = {l.strip() for l in open(sys.argv[2]) if l.strip()} if len(sys.argv) > 2 else set()
    have15 = set((REF / 'have.txt').read_text().split('\n'))
    sdk = set((ROOT / 'build/ios15/sdk.txt').read_text().split('\n'))
    wanted |= {l.split()[0] for l in (SHIMS / 'missing/wanted.txt').read_text().splitlines() if l.strip()}
    wanted |= set((IOS17 / 'sdk-names.txt').read_text().split())
    exists18 = set((REF.parent / '18.6/have.txt').read_text().split('\n'))

    OUT.mkdir(parents=True, exist_ok=True)
    generate_newer_selectors_15(OUT / 'NewerSelectors15.inc')
    # 绝对符号 __swiftImmortalRefCount（与 build_missing.py 保持一致）
    immortal_s = OUT / 'immortal.s'
    immortal_s.write_text('.globl __swiftImmortalRefCount\n.set __swiftImmortalRefCount, 0xe0000004ffffffff\n')

    def edited(s):
        if s not in DEDUPED and s not in EDITS:
            return SHIMS / s
        module, home = next((n.split('@')[0], a) for n, ss, a, _ in MODULES + SALVAGED if s in ss)
        path = OUT / ('deduped_' + s.replace('/', '_'))
        text = without_dups((SHIMS / s).read_text(), module, home, DEDUPED.get(s, ()))
        for pattern, replacement in EDITS.get(s, ()):
            text, times = re.subn(pattern, replacement, text)
            if not times:
                sys.exit(f'{s}: nothing to replace: {pattern}')
        path.write_text(text)
        return path

    def source(s):
        path = edited(s)
        text = path.read_text()
        plain = re.sub(r'@State\b', '@EncorePlainState', text)
        if plain == text:
            return path
        path = OUT / ('plain_' + s.replace('/', '_'))
        path.write_text(plain + '\nfileprivate typealias EncorePlainState = SwiftUI.State\n')
        return path

    def own_names(text):
        return re.sub(
            r'(?m)^( *(?:@objc|RUNTIME)\()(\w+)\)',
            lambda m: f'{m[1]}EncoreOwn_{m[2]})' if '_OBJC_CLASS_$_' + m[2] in have15 else m[0],
            text,
        )

    def objc(s):
        text = (SHIMS / s).read_text()
        cut = own_names(text)
        if cut == text:
            return [SHIMS / s]
        path = OUT / ('trimmed_' + s.replace('/', '_'))
        path.write_text(cut)
        return ['-iquote', (SHIMS / s).parent, path]

    def run(name, args):
        r = subprocess.run([str(a) for a in args], cwd=OUT, capture_output=True, text=True)
        return name, r.returncode, r.stderr

    jobs, objects = [], {}
    with ThreadPoolExecutor(6) as pool:
        for name, sources, abi, more in MODULES:
            objects[name] = OUT / (name.replace('@', '_') + '.o')
            jobs.append(pool.submit(
                run, name,
                SWIFT + more + ['-module-name', name.split('@')[0]]
                + (['-Xfrontend', '-module-abi-name', '-Xfrontend', abi] if abi else [])
                + ['-emit-object', *[source(s) for s in sources], '-o', objects[name]],
            ))
        for s in CSOURCES:
            objects[s] = OUT / (Path(s).stem + Path(s).suffix.replace('.', '_') + '.o')
            extra = (
                ['-fobjc-arc'] if s.endswith('.m')
                else ['-std=c++17', '-fvisibility=hidden', '-fvisibility-inlines-hidden'] if s.endswith('.cpp')
                else []
            )
            if s == 'mobile/AppSelectorGaps.m':
                extra += ['-I', str(OUT)]
            jobs.append(pool.submit(
                run, s, CLANG + extra + ['-c', *(objc(s) if s.endswith('.m') else [SHIMS / s]), '-o', objects[s]],
            ))
        objects['immortal_sym'] = OUT / 'immortal.o'
        jobs.append(pool.submit(run, 'immortal_sym', ['clang', '-target', f'arm64-apple-ios{MIN_IOS}', '-c', immortal_s, '-o', objects['immortal_sym']]))

        # RangeSet
        ranges = [OUT / (n + '.swift') for n in ('RangeSet', 'RangeSetRanges', 'DiscontiguousSlice')]
        for path in ranges:
            text = (SWIFT_SOURCES / path.name).read_text()
            path.write_text(text.replace('subranges.ranges.enumerated().reversed()', 'Array(subranges.ranges.enumerated()).reversed()'))
        objects['RangeSet'] = OUT / 'RangeSet.o'
        jobs.append(pool.submit(run, 'RangeSet', [
            'xcrun', 'swiftc', '-target', mac_sdk.target('26.0'), *mac_sdk.SWIFT,
            '-Xfrontend', '-disable-implicit-string-processing-module-import',
            '-enable-upcoming-feature', 'ConciseMagicFile', '-parse-as-library',
            '-module-name', 'EncoreRangeSet', '-module-abi-name', 'Swift',
            '-O', '-wmo', '-enable-library-evolution', '-enable-builtin-module', '-suppress-warnings',
            '-Xfrontend', '-disable-availability-checking',
            *(f for v in ('5.9', '6.0', '6.1', '6.2') for f in ('-Xfrontend', '-define-availability', '-Xfrontend', f'SwiftStdlib {v}:iOS 15.0')),
            '-emit-object', ROOT / 'scripts/modern/swiftrt/proto/StdlibInternals.swift',
            *ranges, SHIMS / 'missing/runtime/RangeSetOperations.swift', '-o', objects['RangeSet'],
        ]))
        jobs.append(pool.submit(swift_runtime_extras, run, objects))
        jobs.append(pool.submit(compile_observation_and_swiftdata, run, objects))
        jobs.append(pool.submit(enumerated, run, objects))
        failed = [(n, e) for n, c, e in (j.result() for j in jobs) if c]

    critical_failed = []
    for name, error in failed:
        if 'Stack dump:' in error or 'Assertion failed:' in error or 'reporting-bugs' in error:
            crash_lines = [l.strip() for l in error.splitlines() if any(k in l for k in ('Assertion failed', 'error:', 'While ', '1.\t', '2.\t', '3.\t', '4.\t', '5.\t'))][:24]
            summary = '\n   '.join(crash_lines) if crash_lines else error.strip()[:2200]
        else:
            err_lines = [l.rsplit('/', 1)[-1] for l in error.splitlines() if 'error:' in l and l[:1] != ' '][:14]
            summary = '\n   '.join(err_lines) if err_lines else error.strip()[-800:]
        print('NOT COMPILED', name, '|', summary[:2400])
        objects.pop(name, None)
        if name.endswith('15') or name in ('EncoreStreamCompat', 'Dispatch@attrs', 'EncoreDispatchInit', 'EncoreDispatchShim'):
            critical_failed.append(name)
    if critical_failed:
        sys.exit('CRITICAL MODULES FAILED TO COMPILE: ' + ', '.join(critical_failed))

    defined = {s for p in objects.values() if p.exists() for s in defined_names(p)}
    system = have15 - set(FORCED)
    system_types = type_names(system)

    def rescue(name, sources, abi, more, defined_set):
        out, work = OUT / (name + '.o'), OUT / name
        work.mkdir(exist_ok=True)
        command = SWIFT + more + ['-module-name', name, '-Xfrontend', '-module-abi-name', '-Xfrontend', abi, '-emit-object']
        texts = {Path(s).stem: own_names(source(s).read_text()) for s in sources}
        if abi in ('SwiftData', 'TipKit'):
            texts = {n: t if f'import {abi}\n' in t else f'import {abi}\n{t}' for n, t in texts.items()}
        key = hashlib.sha256(json.dumps([
            texts, [str(c) for c in command], (IOS17 / 'salvage.py').read_text(),
            VERSION, len(have15), FORCED, sorted(defined_set),
        ]).encode()).hexdigest()
        if not (out.exists() and (work / 'key').exists() and (work / 'key').read_text() == key):
            def compile_(txts):
                for f in work.glob('*.swift'):
                    f.unlink()
                files = []
                for n, t in txts.items():
                    files.append(work / (n + '.swift'))
                    files[-1].write_text(t)
                _, c, err = run(name, command + [*files, '-o', out])
                if not c:
                    return []
                found = [(m[1], int(m[2]), m[3]) for m in re.finditer(r'^\S*?(\w+)\.swift:(\d+):\d+: error: (.*)$', err, re.M)]
                found += [(m[2], int(m[3]), m[1]) for m in re.finditer(r'^<unknown>:0: error: (.*)\n\S*?(\w+)\.swift:(\d+):\d+: note:', err, re.M)]
                if not found:
                    raise SystemExit(err[-1500:])
                return found
            try:
                _, log = salvage(texts, name, abi, system | defined_set, system_types | type_names(defined_set), compile_)
            except SystemExit as e:
                print('NOT SALVAGED', name, str(e)[-1500:])
                return name, None, set(), 0, 0
            (work / 'log').write_text('\n'.join(log) + '\n')
            (work / 'key').write_text(key)
        new = set(defined_names(out))
        return name, out, new, len((new & sdk) - have15 - defined_set), len((work / 'log').read_text().splitlines())

    run('EncoreTraitStub', SWIFT + [
        '-module-name', 'EncoreTraitStub', '-Xfrontend', '-module-abi-name', '-Xfrontend', 'UIKit',
        '-import-objc-header', SHIMS / 'missing/uikit/UIKitSeam.h',
        '-emit-module', '-emit-module-path', OUT / 'EncoreTraitStub.swiftmodule',
        SHIMS / 'missing/uikit/stub/TraitStub.swift',
    ])

    def chain(groups):
        seen, results = set(defined), []
        for g in groups:
            results.append(rescue(*g, seen))
            seen |= results[-1][2]
        return results

    chains = [[g for g in SALVAGED if g[2] == abi] for abi in dict.fromkeys(g[2] for g in SALVAGED)]
    with ThreadPoolExecutor(4) as pool:
        for results in pool.map(chain, chains):
            for name, out, _, count, left_out in results:
                if not out:
                    continue
                objects[name] = out
                print('salvaged', name, count, 'names;', left_out, 'declarations left out')

    if 'EncoreViews' in objects:
        views = OUT / 'EncoreViews_own.o'
        views.write_bytes(objects['EncoreViews'].read_bytes())
        objects['EncoreViews'] = views
        compat_symbols.keep_system_names(views)
    # 消除已知重复定义符号（避免 ld-prime duplicate atom assertion）
    for obj_key, dup_sym in [
        ('EncoreFoundationSeam', '_$sSS10FoundationE11_charactersSSAA16AttributedStringV13CharacterViewV_tcfC'),
        ('missing/frameworks/VisionBridge.m', '_VNBarcodeSymbologyMSIPlessey'),
        ('../tweak/ios17/compat/WebCredentials17.m', '_$s7SwiftUI20ScrollTargetBehaviorPAAE18_updateEnvironment_7contextyAA0G6ValuesVz_AA01_cdeG7ContextVtF'),
    ]:
        if obj_key in objects and objects[obj_key].exists():
            dedup_o = OUT / ('dedup_' + objects[obj_key].name)
            _, rc_d, _ = run('dedup-' + obj_key, ['ld', '-r', '-arch', 'arm64', '-unexported_symbol', dup_sym, objects[obj_key], '-o', dedup_o])
            if not rc_d:
                objects[obj_key] = dedup_o

    aliases = dict(reversed(l.split()) for l in (SHIMS / 'mobile/aliases.txt').read_text().splitlines() if l.strip())
    # 合并 baseline 兼容模块的 SwiftUI 符号别名（跳过模块描述符 MXM 避免重复冲突）
    for alias_s in (
        'baseline/unitcurve/alias.s',
        'baseline/lazystate/alias.s',
        'baseline/swiftui_ext/alias.s',
        'baseline/transitions/alias.s',
        'missing/uikit/Aliases.s',
    ):
        for target_sym, src_sym in re.findall(r'^\s*\.set\s+(\S+),\s*(\S+)\s*$', (SHIMS / alias_s).read_text(), re.M):
            if target_sym.endswith('MXM') or target_sym in have15:
                continue
            aliases.setdefault(src_sym, target_sym)
    ours, theirs = '_$s10AppIntents27EncoreResolverSpecificationV', '_$s10AppIntents28ResolverSpecificationBuilderO0D0V'
    aliases.update({
        ours + 'Ma': theirs + 'Ma',
        ours + 'Mn': theirs + 'Mn',
        ours + 'AA0dE0AAMc': theirs + 'yx_qd__qd_0_qd_0_Qp_QPGAA0cD0AAMc',
        '_$s7SwiftUI4ViewPAAE22encoreScrollTransition_4axis10transitionQrAA0eF13ConfigurationV_AA4AxisOSgqd__AA17EmptyVisualEffectV_AA0eF5PhaseOtctAA0lM0Rd__lFQOMQ':
            '_$s7SwiftUI4ViewPAAE16scrollTransition_4axis10transitionQrAA06ScrollE13ConfigurationV_AA4AxisOSgqd__AA17EmptyVisualEffectV_AA0hE5PhaseOtYbctAA0lM0Rd__lFQOMQ',
        '_$s7SwiftUI4ViewPAAE22encoreScrollTransition10topLeading14bottomTrailing4axis10transitionQrAA0eF13ConfigurationV_AjA4AxisOSgqd__AA17EmptyVisualEffectV_AA0eF5PhaseOtctAA0pQ0Rd__lFQOMQ':
            '_$s7SwiftUI4ViewPAAE16scrollTransition10topLeading14bottomTrailing4axis10transitionQrAA06ScrollE13ConfigurationV_AjA4AxisOSgqd__AA17EmptyVisualEffectV_AA0lE5PhaseOtYbctAA0pQ0Rd__lFQOMQ',
    })
    opaque, mapped = {}, {}
    for s in (s for _, ss, _, _ in MODULES + SALVAGED for s in ss):
        for given, own in re.findall(r'@_silgen_name\("([^"]+)"\)\s+(?:@\S+\s+)*public (?:nonisolated )?func (\w+)', (SHIMS / s).read_text()):
            opaque[f'{len(own)}{own}'] = '_' + given + 'QOMQ'
        for given, own in re.findall(r'// mapped_name\("([^"]+)"\)\s+public nonisolated func (\w+)', (SHIMS / s).read_text()):
            mapped[f'{len(own)}{own}'] = '_' + given

    provided, alias, twice, clash = {}, {}, [], []
    for name, path in list(objects.items()):
        if not path.exists():
            objects.pop(name, None)
            continue
        for line in subprocess.check_output(['nm', '-mU', str(path)], text=True).splitlines():
            if ' external ' not in line:
                continue
            s = line.split()[-1]
            if s.endswith(('Mn', 'Mp')) and s in have15 and s not in FORCED:
                twice.append((name, s))
            if s in provided:
                clash.append((s, provided[s], name))
            if ' private external ' in line:
                continue
            provided.setdefault(s, name)
            if s.endswith(('QOMQ', 'lF')) and s not in sdk:
                given = (
                    [v for k, v in opaque.items() if k in s and s.endswith('QOMQ')]
                    + [v + 'QOMQ' * s.endswith('QOMQ') for k, v in mapped.items() if k in s]
                )
                if len(given) == 1 and given[0] in sdk and given[0] not in have15:
                    provided.setdefault(given[0], name)
                    alias[s] = given[0]
            if s in aliases:
                provided.setdefault(aliases[s], name)
                alias[s] = aliases[s]
            if name == 'EncoreAccessibilityMore':
                if s.endswith('FocusNotificationsO13LayoutChangedVMa'):
                    dst = '_$s13Accessibility0A12NotificationO13LayoutChangedVMa'
                    provided.setdefault(dst, name)
                    alias[s] = dst
                elif 'FocusNotificationsO13LayoutChangedVAA' in s and s.endswith('WP'):
                    dst = '_$s13Accessibility0A12NotificationO13LayoutChangedVAA01_A13NotificationsAAWP'
                    provided.setdefault(dst, name)
                    alias[s] = dst
                elif s.endswith('FocusNotificationsO13ScreenChangedVMa'):
                    dst = '_$s13Accessibility0A12NotificationO13ScreenChangedVMa'
                    provided.setdefault(dst, name)
                    alias[s] = dst
                elif 'FocusNotificationsO13ScreenChangedVAA' in s and s.endswith('WP'):
                    dst = '_$s13Accessibility0A12NotificationO13ScreenChangedVAA01_A13NotificationsAAWP'
                    provided.setdefault(dst, name)
                    alias[s] = dst
            if name == 'EncoreSection15':
                if s.endswith('7SectionVMa'):
                    dst = '_$s7EncoreX7SectionVMa'
                    provided.setdefault(dst, name)
                    alias[s] = dst
                elif s.endswith('7SectionVMn'):
                    dst = '_$s7EncoreX7SectionVMn'
                    provided.setdefault(dst, name)
                    alias[s] = dst
                elif '7SectionV' in s and s.endswith('Mc') and '4View' in s:
                    dst = '_$s7EncoreX7SectionVyxq_q0_GAA4ViewA2aERzAaER_AaER0_rlMc'
                    provided.setdefault(dst, name)
                    alias[s] = dst

    for name, path in objects.items():
        for s in defined_names(path):
            if s.endswith('QOMQ'):
                provided.setdefault(s, name)

    classes = [(n, s) for s, n in provided.items() if s.startswith('_OBJC_CLASS_$_') and s in have15]
    twice += classes
    for name, s in twice:
        print('TYPE TWICE', name, s)
    for s, one, two in clash:
        if s in sdk and s not in have15:
            print('DEFINED TWICE', s, one, two)

    readable = lambda ns: dict(zip(ns, subprocess.run(['xcrun', 'swift-demangle', '--compact'], input='\n'.join(ns), capture_output=True, text=True).stdout.split('\n')))
    unknown = [s for s in provided if s.startswith('_$s') and s not in sdk and s not in alias]
    lacking = [s for s in sdk | wanted if s.startswith('_$s') and s not in have15 and s not in provided]
    homes = {n.split('@')[0]: abi for n, _, abi, _ in MODULES + SALVAGED if abi}
    homes.update(EncoreIntents='AppIntents', EncoreIntentFiles='AppIntents', EncoreIntentDisplay='AppIntents', EncoreParameters='AppIntents', EncoreShortcuts='AppIntents')
    rename = re.compile(r'\b(%s)\b' % '|'.join(sorted(homes, key=len, reverse=True)))
    renamed = {}
    for s in (s for _, ss, _, _ in MODULES + SALVAGED for s in ss):
        for own, given in re.findall(r'public (?:static )?var (\w+)[^{\n]*\{\s*(?:nonisolated\s*)?@_silgen_name\("\$s([^"]+)v[gs]"\)', (SHIMS / s).read_text()):
            renamed[own] = '_$s' + given + 'vpMV'
    same = lambda text: re.sub(r'\(extension in (\w+)\):(?=\1\.)', '', text)
    plain = {}
    for s, text in readable(unknown).items():
        if s.endswith('vpMV'):
            m = re.search(r'\.(\w+) : ', text)
            if m and m[1] in renamed and renamed[m[1]] in sdk and renamed[m[1]] not in provided and renamed[m[1]] not in have15:
                alias[s] = renamed[m[1]]
                provided.setdefault(renamed[m[1]], provided[s])
                continue
        plain.setdefault(same(rename.sub(lambda m: homes[m[1]], text)), s)
    spelled = 0
    for s, text in readable(lacking).items():
        text = same(text)
        if text not in plain:
            text = text.replace('.__allocating_init(', '.init(', 1)
        if s in provided or text not in plain or plain[text] in alias or s[-2:] == 'fc' != plain[text][-2:]:
            continue
        alias[plain[text]] = s
        provided[s] = provided[plain[text]]
        spelled += 1
    print('told by their text', spelled)

    source_of = {b: a for a, b in alias.items()}
    thunks, calls = {}, {}
    for s in sdk | wanted | exists18:
        method = s[:-4] + 'Tu' if s.endswith('TjTu') else s[:-2] if s.endswith('Tj') else None
        if not method or s in have15 or s in provided or not s.startswith('_$s'):
            continue
        if any(s[i] == 'C' and s[:i + 1] + 'Mn' in have15 for i in range(4, len(s) - 2)):
            calls[s] = method
    text_of = readable(sorted(set(calls.values())))
    for s, method in calls.items():
        ours_m = source_of.get(method, method) if method in provided else plain.get(same(text_of[method]))
        if ours_m:
            thunks[s] = ours_m
    for s, method in thunks.items():
        provided[s] = provided[method]
    print('dispatch thunks', len(thunks))

    tables = [s for s in sorted(sdk | wanted) if s.startswith('_$s') and s.endswith('WP') and s not in have15 and s not in provided and s[:-2] + 'Mc' in provided]
    if tables:
        (OUT / 'tables.c').write_text('#define ENCORE_TABLES(X) %s\n#include "%s"\n' % (
            ' '.join(f'X(t{i}, "{n}", "{n[:-2]}Mc")' for i, n in enumerate(tables)),
            SHIMS / 'missing/swiftui/WitnessTableList.c',
        ))
        _, c_t, err_t = run('tables', CLANG + ['-c', OUT / 'tables.c', '-o', OUT / 'tables.o'])
        if c_t:
            sys.exit(err_t)
        objects['tables'] = OUT / 'tables.o'
        for s in tables:
            provided[s] = 'tables'
    print('witness tables filled at load', len(tables))

    alias.update(REPLACED)
    # 导出 Observation、SwiftData、iOS 15 专属核心运行时补丁以及一切 iOS 15 缺少且 SDK/wanted/18.6 存在的符号
    have = sorted(
        s for s in provided
        if (
            s in wanted or s in sdk or s in exists18
            or s.startswith(('_$s11Observation', '_$s9SwiftData', '_$s18_SwiftData_SwiftUI', '_$s2os21OSAllocatedUnfairLock', '_$ss8Duration', '_$ss5Clock', '_$ss15ContinuousClock', '_$ss15SuspendingClock', '_$ss15InstantProtocol'))
            or provided[s] in (
                'EncoreArraySpec15', 'EncoreClock15', 'EncoreOS15', 'EncoreFoundation15',
                'EncoreLocale15', 'EncoreSwiftUI15', 'EncoreCoord15', 'EncoreLayout15', 'EncorePlaceholder15', 'EncoreUIKit15',
                'EncoreSection15', 'EncoreStringProcessing15', 'EncoreActivityKit15', 'EncoreTraits15',
                'EncoreStreamCompat', 'Dispatch@attrs', 'EncoreDispatchInit', 'EncoreDispatchShim',
                'EncoreUnitCurve', 'EncoreLazyState', 'EncoreTransitions', 'EncoreBindable', 'EncoreSwiftUIExt',
                'missing/runtime/SmallEntries.s', '../tweak/ios15/compat/ArrayCopy15.s',
            )
        )
        and s not in have15
    )
    idle = {g[0] for g in SALVAGED} - {provided[s] for s in have}
    use = set(objects) - idle
    print('not needed:', ' '.join(sorted(n for n in idle if n in objects)))

    # 仅导出实际在最终输入对象中存在的符号，并严格去重 aliases（禁止别名目标重复或与真实符号同名导致 ld-prime 断言崩溃）
    real_defined = {s for n in use for s in defined_names(objects[n])}
    clean_aliases = {}
    for a, b in [*alias.items(), *((m, s) for s, m in thunks.items())]:
        if a == b:
            continue
        if a not in real_defined:
            continue
        if b in real_defined:
            continue
        if b not in clean_aliases:
            clean_aliases[b] = a

    exports_all = have + [s for s in [*FORCED, *REPLACED.values(), *OWN, *STANDINS] if s not in have]
    available_after_alias = real_defined | set(clean_aliases.keys())
    exports_final = sorted(dict.fromkeys(s for s in exports_all if s in available_after_alias))
    exports_set = set(exports_final)
    (OUT / 'exports').write_text('\n'.join(exports_final) + '\n')
    (OUT / 'aliases').write_text(''.join(
        f'{a} {b}\n' for b, a in sorted(clean_aliases.items())
        if b in exports_set
    ))

    frameworks = (
        'CoreLocation Foundation Combine UIKit CoreGraphics StoreKit AppIntents WidgetKit SwiftUI HealthKit '
        'AuthenticationServices Contacts CryptoKit AVFoundation CoreMedia ImageIO IOSurface VideoToolbox Metal '
        'QuartzCore Charts Translation AVKit Accessibility PencilKit PassKit Symbols Accelerate ExtensionFoundation '
        'CoreSpotlight Network Security _AppIntents_SwiftUI _AVKit_SwiftUI _AuthenticationServices_SwiftUI '
        '_MapKit_SwiftUI MapKit VisionKit Vision CoreML LocalAuthentication UniformTypeIdentifiers CoreTransferable '
        'WebKit ShazamKit Photos JavaScriptCore SwiftData CoreData TipKit CoreText ActivityKit Intents MediaPlayer '
        'AudioToolbox CoreAudio CoreVideo QuickLook PhotosUI ContactsUI EventKit UserNotifications BackgroundTasks '
        'CoreBluetooth SpriteKit SceneKit ARKit RealityKit GameKit NaturalLanguage Speech CloudKit CoreMotion '
        'CoreImage AVFAudio'
    ).split()
    linked = [mac_sdk.as_ios(objects[n], OUT / ('ios_' + objects[n].name)) for n in sorted(use)]
    # 仅保留 Catalyst -> iOS 版本判断转发，剔除指向未改名 EncoreViews.Section 的旧别名
    version_s = OUT / 'Version15.s'
    version_s.write_text(
        '.text\n.p2align 2\n'
        '.globl _$ss33_stdlib_isVariantOSVersionAtLeastyBi1_Bw_BwBwtF\n'
        '_$ss33_stdlib_isVariantOSVersionAtLeastyBi1_Bw_BwBwtF:\n'
        '    b _$ss26_stdlib_isOSVersionAtLeastyBi1_Bw_BwBwtF\n'
        '.globl _$ss042_stdlib_isOSVersionAtLeastOrVariantVersiondE0yBi1_Bw_BwBwBwBwBwtF\n'
        '.p2align 2\n'
        '_$ss042_stdlib_isOSVersionAtLeastOrVariantVersiondE0yBi1_Bw_BwBwBwBwBwtF:\n'
        '    mov w0, w3\n    mov w1, w4\n    mov w2, w5\n'
        '    b _$ss26_stdlib_isOSVersionAtLeastyBi1_Bw_BwBwtF\n'
    )
    _, code_v, err_v = run('Version', ['clang', '-target', f'arm64-apple-ios{MIN_IOS}', '-c', version_s, '-o', OUT / 'Version.o'])
    if code_v:
        sys.exit(err_v)

    link = mac_sdk.link_library(
        OUT / 'EncoreApps15.dylib', [*linked, OUT / 'Version.o'],
        '/usr/lib/EncoreApps16.dylib', MIN_IOS,
        REF / 'tbds', REF.parent / '18.6/tbds', frameworks,
        ['-exported_symbols_list', OUT / 'exports', '-alias_list', OUT / 'aliases'],
    )
    _, code, error = run('link', link)
    print('linked' if not code else 'LINK FAILED\n' + error[-6000:], len(exports_final), 'names from', len(use), 'sources')
    # 启动构造函数安全巡检：剔除 encore_fill_listed_tables 中会调用 iOS 15 缺失 weak import 的表并重链，防止 dlopen 时跳 0x0 崩溃
    if not code and tables:
        unsafe_wt = find_unsafe_witness_tables(OUT / 'EncoreApps15.dylib', have15)
        if unsafe_wt:
            print(f'filtering {len(unsafe_wt)} unsafe constructor witness tables for iOS 15.6.1:')
            for wp, miss in sorted(unsafe_wt.items()):
                print(f'  SKIP {wp} -> {", ".join(miss)}')
            tables = [s for s in tables if s not in unsafe_wt]
            exports_final = [s for s in exports_final if s not in unsafe_wt]
            exports_set = set(exports_final)
            (OUT / 'exports').write_text('\n'.join(exports_final) + '\n')
            (OUT / 'aliases').write_text(''.join(
                f'{a} {b}\n' for b, a in sorted(clean_aliases.items())
                if b in exports_set
            ))
            if tables:
                (OUT / 'tables.c').write_text('#define ENCORE_TABLES(X) %s\n#include "%s"\n' % (
                    ' '.join(f'X(t{i}, "{n}", "{n[:-2]}Mc")' for i, n in enumerate(tables)),
                    SHIMS / 'missing/swiftui/WitnessTableList.c',
                ))
                _, c_t2, err_t2 = run('tables-safe', CLANG + ['-c', OUT / 'tables.c', '-o', OUT / 'tables.o'])
                if c_t2:
                    sys.exit(err_t2)
                objects['tables'] = OUT / 'tables.o'
            else:
                objects.pop('tables', None)
                use.discard('tables')
            linked = [mac_sdk.as_ios(objects[n], OUT / ('ios_' + objects[n].name)) for n in sorted(use)]
            link = mac_sdk.link_library(
                OUT / 'EncoreApps15.dylib', [*linked, OUT / 'Version.o'],
                '/usr/lib/EncoreApps16.dylib', MIN_IOS,
                REF / 'tbds', REF.parent / '18.6/tbds', frameworks,
                ['-exported_symbols_list', OUT / 'exports', '-alias_list', OUT / 'aliases'],
            )
            _, code, error = run('relink-safe', link)
            print('relinked safe' if not code else 'RELINK FAILED\n' + error[-6000:], len(exports_final), 'names,', len(tables), 'witness tables')
    if not code:
        real = set(defined_names(OUT / 'EncoreApps15.dylib'))
        hidden = [n for n in exports_final if n not in real]
        for n in hidden[:30]:
            print('HIDDEN', n)
        if hidden:
            code = 1

    # 伴随运行库
    if not code:
        code = build_companion_dylibs(run, have15)

    # 数据表
    darwin = REF / 'tbds/libswiftDarwin.dylib.tbd'
    split = set()
    whole = set(re.findall(r'_\$s[\w$]+', darwin.read_text()))
    for n in (1, 2, 3):
        tbd_p = Path(mac_sdk.SDK) / f'usr/lib/swift/libswift_DarwinFoundation{n}.tbd'
        if tbd_p.exists():
            split |= whole & {'_' + x.lstrip('_') for x in re.findall(r'_\$s[\w$]+', tbd_p.read_text())}
    data = OUT / 'data'
    data.mkdir(exist_ok=True)
    (data / 'split-overlays.txt').write_text('\n'.join(sorted(split)) + '\n')
    (data / 'forced.txt').write_text('\n'.join([*FORCED, *REPLACED.values(), *OWN]) + '\n')
    (data / 'catalog.tsv').write_text('')
    print('split overlay names', len(split))
    print('of the wanted', len(wanted), 'missing still', len(wanted - set(have)))
    (OUT / 'left').write_text('\n'.join(sorted(wanted - set(have))) + '\n')

    # 强导入与 minOS 硬门禁
    if not code:
        code = verify_outputs(have15)

    return code or bool(twice)


if __name__ == '__main__':
    sys.exit(main())
