[中文](README.md) | [English](README.en.md) | **日本語**

# feedback-sdk：「フィードバックを送る」ダイアログ SDK

Prompt2App の OSS アプリに組み込む共通のフィードバックダイアログです。ユーザーはボタンを押して問題を記入し、任意で連絡先とスクリーンショットを添付するだけで、Prompt2App のバックエンドに直接送信されます。GitHub アカウントやメールソフトは不要です。

- **JS 版**：`js/p2a-feedback.js`。依存なし、ビルド不要。Tauri（React / 素の JS）、Electron、Chrome MV3 拡張のページ（popup / options）で使えます。
- **Swift 版**：`swift/P2AFeedback.swift`。AppKit / Foundation / ImageIO のみに依存します。macOS 12 以上。`swiftc` で直接コンパイルするメニューバーアプリで使えます。
- 画面は中国語・英語・日本語に対応し、システムの言語に従います。ライト / ダークもシステムに追従します。

## プライバシー

送信するのは次の内容だけです。それ以外のデータは一切送信しません。

- ユーザーが入力した内容：問題の説明、任意の連絡先、任意のスクリーンショット
- アプリの slug、アプリのバージョン、OS のバージョン、表示言語、プラットフォーム（macOS / Windows / Chrome など）
- 組み込み側が `extra` で明示的に渡した診断情報。自動では収集しません。

連絡先はローカルにのみ保存されます（JS は `localStorage`、Swift は `UserDefaults`）。次回の入力欄に自動で入ります。

## API

`POST https://prompt2app.cn/api/app-feedback`。ネットワークエラー、タイムアウト、5xx、413 の場合は `https://prompt2app.dev/api/app-feedback` に 1 回だけ再送します。429（送信回数の上限）では切り替えません。

リクエストボディ：`{ app, version, platform, os, lang, text, contact, image, website }`。`website` はハニーポット用のフィールドで、SDK は常に空文字を送ります。`image` は `data:image/jpeg;base64,...` 形式で、デコード後 900KB 以下です。SDK が自動で圧縮します（長辺 1600px 以下）。

## JS 版の組み込み

ファイルは ES module（`export` を含む）です。`<script type="module">` で読み込むか、別のモジュールから `import` してください。`window.P2AFeedback` にも登録されるので、`type="module"` のページではグローバル変数としても使えます。

```js
import P2AFeedback from './p2a-feedback.js';

// ダイアログを表示
P2AFeedback.open({
  app: '100mail',        // slug：100bot / 100shot / ppdesk / 100pass / 100mail / localblock / 100night / quickswitch / weblink-launcher
  version: '1.2.3',
  theme: 'auto',         // 'auto' | 'light' | 'dark'（既定は auto）
  lang: undefined,       // 未指定なら navigator.language
  contact: undefined,    // 未指定なら前回の連絡先を入力
  extra: { page: 'settings', dbVersion: 7 }, // 本文末尾に診断情報として追加（ユーザーには表示されない）
  onSuccess: (res) => console.log(res.id),
});

// 表示せずに送信するだけ
const res = await P2AFeedback.send({ app: '100mail', version: '1.2.3', text: 'ボタンが反応しません', contact: 'a@b.com' });
```

`open()` のオプション：`app` と `version`（必須）、`platform`、`os`、`lang`、`contact`、`theme`、`extra`、`endpoint`（デバッグ用。文字列または配列で既定の送信先を上書き）、`timeout`（ミリ秒、既定 15000）、`onSuccess`、`onClose`。`platform` と `os` を省略した場合は自動判定します。拡張のページでは `chrome` / `edge` / `firefox` になり、それ以外は `userAgentData` または UA から判定します。

`P2AFeedback.prepareImage(blob)` は画像だけを圧縮し、data URL を返します。

## プラットフォーム別の設定

### Tauri（React または素の JS）

`js/p2a-feedback.js` をフロントエンドのソース（例：`src/lib/`）にコピーし、設定画面やメニューのイベントから `open()` を呼びます。Tauri の WebView は CSP で通信先を制限するため、`tauri.conf.json` で 2 つのドメインを許可してください。

```json
"security": {
  "csp": "default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'"
}
```

`img-src` に `data:` がないとスクリーンショットのサムネイルが表示されません。

### Electron（レンダラープロセス）

JS ファイルを同様にコピーします。レンダラーのページの CSP `<meta>` に `connect-src` と `img-src data:` を追加してください。

```html
<meta http-equiv="Content-Security-Policy"
      content="default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'">
```

### Chrome MV3 拡張（popup / options ページ）

JS ファイルを拡張のディレクトリに置き、`popup.html` または `options.html` から読み込みます。MV3 の拡張ページは既定で inline script を禁止しているため、**インラインの `<script>` は書かないでください**。ロジックは別の `.js` ファイルに置きます。

```html
<!-- popup.html -->
<button id="feedback">フィードバック</button>
<script type="module" src="popup.js"></script>
```

```js
// popup.js
import P2AFeedback from './p2a-feedback.js';
document.getElementById('feedback').addEventListener('click', () => {
  P2AFeedback.open({ app: '100night', version: chrome.runtime.getManifest().version });
});
```

- `host_permissions` は不要です。サーバーは `Access-Control-Allow-Origin: *` を返します。
- manifest で `extension_pages` の CSP を独自に定義し `connect-src` を書いている場合は、`https://prompt2app.cn https://prompt2app.dev` を追加してください。
- スタイルは Shadow DOM 内の constructable stylesheet で注入するため、`style-src 'unsafe-inline'` は不要です。対応していないブラウザでは `<style>` 要素にフォールバックし、その場合は inline style の許可が必要です。
- ダイアログは開いたページの中に表示され、popup を閉じると一緒に消えます。「フィードバック」ボタンは popup か options ページに置くことをおすすめします。

### Swift（メニューバーアプリ、swiftc でビルド）

`swift/P2AFeedback.swift` をソースディレクトリに追加し、`main.swift` と一緒にコンパイルします。例：QuickSwitch や 100shot の `build.sh` にこのファイルを加えます。

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 main.swift P2AFeedback.swift -o app
```

```swift
// 「フィードバックを送る」メニュー項目のコールバック
P2AFeedback.open(app: "100shot", version: "1.0.0")   // lang は未指定ならシステムの言語
```

- ウィンドウは自動的にアクティブになります（`NSApp.activate`）。LSUIElement のメニューバーアプリでも使えます。
- 「編集」メニューがない場合、SDK が非表示のメニューを追加し、入力欄で ⌘V や ⌘A が使えるようにします。
- アプリが App Sandbox を使っている場合は、entitlements に `com.apple.security.network.client` を追加してください。追加しないと通信に失敗します。
- スクリーンショットはファイル選択、またはクリップボードに画像がある場合の貼り付けで追加できます。
- 連絡先は `UserDefaults` のキー `p2a.feedback.contact` に保存されます。

## 他のリポジトリへの同期

このリポジトリがソースです。各アプリのリポジトリにあるコピーは直接編集しないでください。スクリプトで同期します。

```bash
scripts/sync.sh /path/to/100mail/src/lib js        # p2a-feedback.js としてコピー
scripts/sync.sh /path/to/quickswitch swift         # P2AFeedback.swift としてコピー
```

コピーされたファイルの先頭には、ソースとバージョン番号を示すヘッダーが付きます。

## ローカルでのテスト

```bash
python3 -m http.server 8880 --directory .          # http://127.0.0.1:8880/demo/index.html を開く
node tests/mock-server.mjs                          # ポート 8878 のモックサーバー
```

`demo/index.html` は URL パラメータに対応しています：`?open=1&lang=zh|en|ja&theme=auto|light|dark&endpoint=アドレス1,アドレス2`。

Swift のデモ：

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 swift/demo/main.swift swift/P2AFeedback.swift -o swift/demo/build/demo
swift/demo/build/demo ja           # ウィンドウを表示
swift/demo/build/demo --prepare <画像のパス>   # 画像の圧縮だけをテスト
```

## ライセンス

MIT License。[LICENSE](LICENSE) を参照してください。
