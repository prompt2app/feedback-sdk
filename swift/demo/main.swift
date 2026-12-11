// 演示程序：swiftc swift/demo/main.swift swift/P2AFeedback.swift -o swift/demo/build/demo
// 用法：demo [zh|en|ja]              弹出反馈窗口
//       demo --snapshot 输出.png [语言] 弹出窗口后把窗口内容渲染成 PNG 并退出（无需屏幕录制权限）
//       demo --prepare <图片路径>       只测试图片压缩，打印 data URL 长度
import AppKit
import Foundation

let args = CommandLine.arguments
if args.count >= 3 && args[1] == "--prepare" {
    let url = URL(fileURLWithPath: args[2])
    if let dataURL = P2AFeedback.prepareImage(fileURL: url) {
        print("data URL 长度: \(dataURL.count)，解码后约 \((dataURL.count - 23) * 3 / 4) 字节")
    } else {
        print("压缩失败")
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

if args.count >= 3 && args[1] == "--snapshot" {
    let output = args[2]
    let lang = args.count >= 4 ? args[3] : nil
    P2AFeedback.open(app: "100shot", version: "1.0.0", lang: lang)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        guard let window = NSApp.windows.first(where: { $0.isVisible }), let view = window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds),
              let png = { () -> Data? in view.cacheDisplay(in: view.bounds, to: rep); return rep.representation(using: .png, properties: [:]) }() else {
            print("截图失败")
            exit(1)
        }
        try? png.write(to: URL(fileURLWithPath: output))
        print("已保存 \(output)（\(Int(view.bounds.width))x\(Int(view.bounds.height))）")
        exit(0)
    }
    app.run()
}

let lang = args.count >= 2 ? args[1] : nil
P2AFeedback.open(app: "100shot", version: "1.0.0", lang: lang)
app.run()
