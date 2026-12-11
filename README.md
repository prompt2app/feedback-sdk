**中文** | [English](README.en.md) | [日本語](README.ja.md)

# feedback-sdk：「反馈问题」弹窗 SDK

给 Prompt2App 组织下的开源软件用的统一「反馈问题」弹窗。用户点一下，填写问题、可选联系方式和截图，直接提交到 Prompt2App 后台，不需要跳转到 GitHub 或邮件。

- **JS 版**：`js/p2a-feedback.js`，零依赖、无需构建，适用于 Tauri（React / 原生 JS）、Electron、Chrome MV3 插件（popup / options 页）。
- **Swift 版**：`swift/P2AFeedback.swift`，只依赖 AppKit / Foundation / ImageIO，macOS 12+，适用于 swiftc 直接编译的菜单栏应用。
- 中文、英文、日文界面，跟随系统语言；深色 / 浅色自动适配。

## 隐私说明

只发送以下内容，不上报任何其他数据：

- 用户在弹窗里填写的问题描述、联系方式（选填）、截图（选填）；
- 软件名、软件版本、系统版本、界面语言、平台类型（macOS / Windows / Chrome 等）；
- 调用方通过 `extra` 主动附加的诊断信息（由接入方决定，不会自动收集）。

联系方式只保存在本机（JS 版用 `localStorage`，Swift 版用 `UserDefaults`），用于下次自动填入。

## 接口

`POST https://prompt2app.cn/api/app-feedback`，失败（网络错误、超时、5xx、413）自动改用 `https://prompt2app.dev/api/app-feedback`。429 表示提交太频繁，不会切换地址。

请求体：`{ app, version, platform, os, lang, text, contact, image, website }`。`website` 是蜜罐字段，SDK 永远发空字符串。`image` 是 `data:image/jpeg;base64,...`，解码后不超过 900KB，SDK 会自动压缩（长边不超过 1600px）。

## JS 版接入

文件是 ES module（含 `export`），请用 `<script type="module">` 引入，或者在 ES module 里 `import`。同时会挂到 `window.P2AFeedback`，所以在 `type="module"` 的页面里也可以直接用全局变量。

```js
import P2AFeedback from './p2a-feedback.js';

// 弹出弹窗
P2AFeedback.open({
  app: '100mail',        // 软件 slug：100bot / 100shot / ppdesk / 100pass / 100mail / localblock / 100night / quickswitch / weblink-launcher
  version: '1.2.3',
  theme: 'auto',         // 'auto' | 'light' | 'dark'，默认 auto
  lang: undefined,       // 不传则按 navigator.language 判断
  contact: undefined,    // 不传则自动填入上次的联系方式
  extra: { 当前页面: 'settings', 数据库版本: 7 }, // 拼到正文末尾的诊断信息（用户看不到）
  onSuccess: (res) => console.log(res.id),
});

// 只发送，不出界面
const res = await P2AFeedback.send({ app: '100mail', version: '1.2.3', text: '按钮没反应', contact: 'a@b.com' });
```

`open()` 的选项：`app`（必填）、`version`（必填）、`platform`、`os`、`lang`、`contact`、`theme`、`extra`、`endpoint`（调试用，字符串或数组，覆盖默认地址）、`timeout`（毫秒，默认 15000）、`onSuccess`、`onClose`。`platform` 和 `os` 不传时自动推断：扩展页面推断为 `chrome` / `edge` / `firefox`，其他情况按 `userAgentData` 或 UA 推断系统。

`P2AFeedback.prepareImage(blob)` 可单独用来压缩图片，返回 data URL。

## 各平台接入

### Tauri（React 或原生 JS）

把 `js/p2a-feedback.js` 复制到前端源码目录（例如 `src/lib/`），在设置页或菜单事件里调用 `open()`。Tauri 的 WebView 通过 CSP 限制网络请求，`tauri.conf.json` 里要允许两个域名：

```json
"security": {
  "csp": "default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'"
}
```

`img-src` 要有 `data:`，否则截图缩略图显示不出来。

### Electron（渲染进程）

同样复制 JS 文件，在渲染进程页面的 CSP `<meta>` 里加上 `connect-src` 和 `img-src data:`：

```html
<meta http-equiv="Content-Security-Policy"
      content="default-src 'self'; connect-src 'self' https://prompt2app.cn https://prompt2app.dev; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'">
```


### Chrome MV3 插件（popup / options 页）

把 JS 文件放进插件目录，在 `popup.html` 或 `options.html` 里引入。MV3 扩展页面的默认 CSP 禁止 inline script，所以**不要写 `<script>` 内联代码**，把逻辑放在独立的 `.js` 文件里：

```html
<!-- popup.html -->
<button id="feedback">反馈问题</button>
<script type="module" src="popup.js"></script>
```

```js
// popup.js
import P2AFeedback from './p2a-feedback.js';
document.getElementById('feedback').addEventListener('click', () => {
  P2AFeedback.open({ app: '100night', version: chrome.runtime.getManifest().version });
});
```

- 不需要 `host_permissions`，服务端返回 `Access-Control-Allow-Origin: *`。
- 如果在 manifest 里自定义了 `extension_pages` 的 CSP 并写了 `connect-src`，要加上 `https://prompt2app.cn https://prompt2app.dev`。
- 样式用 Shadow DOM 内的 constructable stylesheet 注入，不需要 `style-src 'unsafe-inline'`；浏览器不支持时会退回到 `<style>` 元素，此时需要允许 inline style。
- 弹窗依附于当前页面，popup 关闭后弹窗也会消失，所以建议把「反馈问题」按钮放在 popup 或 options 页。

### Swift（菜单栏应用，swiftc 编译）

把 `swift/P2AFeedback.swift` 放进源码目录，和 `main.swift` 一起编译，例如 QuickSwitch 或 100shot 的 `build.sh` 直接加上这个文件即可：

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 main.swift P2AFeedback.swift -o app
```

```swift
// 菜单项「反馈问题」的回调
P2AFeedback.open(app: "100shot", version: "1.0.0")   // lang 不传则按系统语言
```

- 窗口会自动激活（`NSApp.activate`），菜单栏应用（LSUIElement）里同样可用。
- 没有「编辑」菜单时，SDK 会补一个隐藏的，保证 ⌘V / ⌘A 在输入框里生效。
- 如果应用开了 App Sandbox，需要在 entitlements 里加 `com.apple.security.network.client`，否则请求会失败。
- 截图可以用「选择图片」，也可以直接粘贴（剪贴板里是图片时）。
- 联系方式存在 `UserDefaults`，键名是 `p2a.feedback.contact`。

## 同步到各仓库

本仓库是源头，各软件仓库里放的是复制品，不要直接改。用脚本同步：

```bash
scripts/sync.sh /path/to/100mail/src/lib js        # 复制成 p2a-feedback.js
scripts/sync.sh /path/to/quickswitch swift         # 复制成 P2AFeedback.swift
```

复制后的文件头会写明来源和版本号。

## 本地测试

```bash
python3 -m http.server 8880 --directory .          # 打开 http://127.0.0.1:8880/demo/index.html
node tests/mock-server.mjs                          # 本地 mock 服务器，端口 8878
```

`demo/index.html` 支持 URL 参数：`?open=1&lang=zh|en|ja&theme=auto|light|dark&endpoint=地址1,地址2`。

Swift 演示程序：

```bash
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 swift/demo/main.swift swift/P2AFeedback.swift -o swift/demo/build/demo
swift/demo/build/demo zh          # 弹出窗口
swift/demo/build/demo --prepare 图片路径   # 只测试图片压缩
```

## 许可证

MIT License，见 [LICENSE](LICENSE)。
