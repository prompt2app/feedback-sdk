[中文](README.md) | **English** | [日本語](README.ja.md)

# feedback-sdk: "Send Feedback" dialog SDK

A shared "Send Feedback" dialog for Prompt2App open-source apps. The user clicks once, writes the problem, optionally adds a contact and a screenshot, and it is submitted straight to the Prompt2App backend. No GitHub account or mail client needed.

- **JS version**: `js/p2a-feedback.js`. Zero dependencies, no build step. Works in Tauri (React or plain JS), Electron, and Chrome MV3 extension pages (popup / options).
- **Swift version**: `swift/P2AFeedback.swift`. Depends only on AppKit / Foundation / ImageIO. macOS 12+. Works in menu-bar apps compiled directly with `swiftc`.
- UI in Chinese, English and Japanese, following the system language. Light and dark themes follow the system.

## Privacy

Only the following is sent. Nothing else is reported:

- what the user typed: the description, the optional contact and the optional screenshot;
- app slug, app version, OS version, UI language and platform (macOS / Windows / Chrome, etc.);
- diagnostic data that the integrating app explicitly passes in `extra`. Nothing is collected automatically.

The contact is stored only on the local machine (`localStorage` in JS, `UserDefaults` in Swift) to pre-fill the next time.

## API

`POST https://prompt2app.cn/api/app-feedback`. On a network error, timeout, 5xx or 413, the SDK retries once at `https://prompt2app.dev/api/app-feedback`. A 429 (too many requests) is not retried.

Request body: `{ app, version, platform, os, lang, text, contact, image, website }`. `website` is a honeypot field and is always sent as an empty string. `image` is a `data:image/jpeg;base64,...` string, at most 900KB after decoding. The SDK compresses screenshots automatically (longest side at most 1600px).

## JS integration

The file is an ES module (it contains `export`). Load it with `<script type="module">` or `import` it from another module. It also sets `window.P2AFeedback`, so pages loaded as `type="module"` can use the global too.

```js
import P2AFeedback from './p2a-feedback.js';

// Show the dialog
P2AFeedback.open({
  app: '100mail',        // slug: 100bot / 100shot / ppdesk / 100pass / 100mail / localblock / 100night / quickswitch / weblink-launcher
  version: '1.2.3',
  theme: 'auto',         // 'auto' | 'light' | 'dark' (default auto)
  lang: undefined,       // defaults to navigator.language
  contact: undefined,    // defaults to the last saved contact
  extra: { page: 'settings', dbVersion: 7 }, // appended to the text as diagnostics (not shown to the user)
  onSuccess: (res) => console.log(res.id),
});

// Send only, no UI
const res = await P2AFeedback.send({ app: '100mail', version: '1.2.3', text: 'The button does nothing', contact: 'a@b.com' });
```

`open()` options: `app` and `version` (required), `platform`, `os`, `lang`, `contact`, `theme`, `extra`, `endpoint` (debugging only; a string or an array that overrides the default addresses), `timeout` (ms, default 15000), `onSuccess`, `onClose`. If `platform` or `os` is omitted it is inferred: extension pages report `chrome`, `edge` or `firefox`; otherwise the platform comes from `userAgentData` or the UA string.

`P2AFeedback.prepareImage(blob)` compresses an image on its own and returns a data URL.

## Per-platform setup

### Tauri (React or plain JS)

Copy `js/p2a-feedback.js` into the frontend source (for example `src/lib/`) and call `open()` from a settings page or menu event. Tauri's WebView enforces a CSP, so allow both domains in `tauri.conf.json`:

```json
"security": {
  "csp": "default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'"
}
```

`img-src` must include `data:`, or the screenshot thumbnail will not display.

### Electron (renderer)

Copy the JS file the same way. Add `connect-src` and `img-src data:` to the renderer page's CSP `<meta>` tag:

```html
<meta http-equiv="Content-Security-Policy"
      content="default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'">
```

### Chrome MV3 extension (popup / options page)

Put the JS file in the extension directory and load it from `popup.html` or `options.html`. MV3 extension pages block inline script by default, so **do not write inline `<script>` code**. Keep the logic in a separate `.js` file:

```html
<!-- popup.html -->
<button id="feedback">Send feedback</button>
<script type="module" src="popup.js"></script>
```

```js
// popup.js
import P2AFeedback from './p2a-feedback.js';
document.getElementById('feedback').addEventListener('click', () => {
  P2AFeedback.open({ app: '100night', version: chrome.runtime.getManifest().version });
});
```

- No `host_permissions` needed. The server returns `Access-Control-Allow-Origin: *`.
- If you define a custom `extension_pages` CSP with `connect-src`, add `https://prompt2app.cn https://prompt2app.dev`.
- Styles are injected through a constructable stylesheet inside Shadow DOM, so `style-src 'unsafe-inline'` is not needed. Browsers without constructable stylesheets fall back to a `<style>` element, which does need inline styles allowed.
- The dialog lives in the page it is opened from, and it disappears when the popup closes. So put the "Send feedback" button on the popup or options page.

### Swift (menu-bar app, compiled with swiftc)

Add `swift/P2AFeedback.swift` to the source directory and compile it together with `main.swift`. For example, add it to the `build.sh` of QuickSwitch or 100shot:

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 main.swift P2AFeedback.swift -o app
```

```swift
// Callback of the "Send feedback" menu item
P2AFeedback.open(app: "100shot", version: "1.0.0")   // lang defaults to the system language
```

- The window activates itself (`NSApp.activate`), so it works in menu-bar apps (LSUIElement).
- If the app has no Edit menu, the SDK adds a hidden one so that ⌘V and ⌘A work in the text fields.
- If the app uses App Sandbox, add `com.apple.security.network.client` to its entitlements, or the request will fail.
- Screenshots can be chosen with the file picker or pasted when the clipboard holds an image.
- The contact is saved in `UserDefaults` under `p2a.feedback.contact`.

## Syncing into other repositories

This repository is the source. The copies in each app repository are not to be edited by hand. Sync them with the script:

```bash
scripts/sync.sh /path/to/100mail/src/lib js        # copies to p2a-feedback.js
scripts/sync.sh /path/to/quickswitch swift         # copies to P2AFeedback.swift
```

The copied file starts with a header naming the source and the version.

## Local testing

```bash
python3 -m http.server 8880 --directory .          # open http://127.0.0.1:8880/demo/index.html
node tests/mock-server.mjs                          # local mock server on port 8878
```

`demo/index.html` accepts URL parameters: `?open=1&lang=zh|en|ja&theme=auto|light|dark&endpoint=addr1,addr2`.

Swift demo:

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 swift/demo/main.swift swift/P2AFeedback.swift -o swift/demo/build/demo
swift/demo/build/demo en           # show the window
swift/demo/build/demo --prepare <image path>   # test image compression only
```

## License

MIT License. See [LICENSE](LICENSE).
