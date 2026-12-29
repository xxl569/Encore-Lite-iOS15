# Optional Orca IDE support for WebKit before iOS 16.4

Orca checks whether the page can run a lookbehind expression before
loading any routes. Changing the displayed OS version cannot fix this.
The optional plug-in uses the local Orca translator to generate a small
table of UTF-8 byte offsets and replacements for each affected asset.
It needs the Orca mobile dependencies, the local iOS 16.3 helper exporting
`createPageRegExp` in `mobile/scripts/ios-16-3/page-regexp.mjs`, and the
generated terminal script from the matching mobile checkout. The helper is
a separate build input. A standard Encore build does not require it.

```sh
export ENCORE_ORCA_PLUGIN="$PWD/build/tweak/orca"
python3 tweak/orca/build.py "$ORCA_SOURCE" /Applications/Orca.app "$ENCORE_ORCA_PLUGIN"
python3 tweak/build.py
```

Regenerate the table when the desktop application changes. Only the
`com.stably.orca.mobile` main app on iOS 16.0–16.3.x is eligible. Orca
resolves requests and supplies the data. The plug-in matches exact SHA-256
digests before translating an asset on the private orca-mobile-web scheme
or the terminal script at the end of its native HTML. Unknown scripts,
other WebViews and the system version stay unchanged. No desktop app
or generated script bundle is required on the phone.
