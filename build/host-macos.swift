// CrushMonitor macOS 宿主：原生窗口 + WKWebView，自己起 node 服务，关窗即退出。
// 编译：swiftc -O -swift-version 5 host-macos.swift -o CrushMonitor -framework Cocoa -framework WebKit
import Cocoa
import WebKit

let port = ProcessInfo.processInfo.environment["PORT"] ?? "3178"
let baseURL = "http://127.0.0.1:\(port)/"

func appSupportDir() -> URL {
    let fm = FileManager.default
    let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = support.appendingPathComponent("CrushMonitor", isDirectory: true)
    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var webView: WKWebView!
    var server: Process?
    var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        setupSignals()

        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1180, height: 840))

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 840),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "好感监控器"
        window.minSize = NSSize(width: 860, height: 600)
        window.contentView = webView
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if healthOK() {
            // 已经有实例在跑（比如用户自己 npm start 了）
            webView.load(URLRequest(url: URL(string: baseURL)!))
        } else {
            startServer()
            waitForServer(60)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) { server?.terminate() }

    func windowWillClose(_ notification: Notification) {
        server?.terminate()
        NSApp.terminate(nil)
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "关于 好感监控器",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: "退出 好感监控器",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appItem.submenu = appMenu
        NSApp.mainMenu = main
    }

    func setupSignals() {
        // 被 kill / Ctrl+C 时也走正常退出流程，顺便把 node 子进程停掉
        for sig in [SIGTERM, SIGINT] {
            signal(sig, SIG_IGN)
            let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            src.setEventHandler { NSApp.terminate(nil) }
            src.resume()
            signalSources.append(src)
        }
    }

    func healthOK() -> Bool {
        guard let url = URL(string: baseURL + "api/health") else { return false }
        var req = URLRequest(url: url)
        req.timeoutInterval = 1.5
        let sem = DispatchSemaphore(value: 0)
        var ok = false
        URLSession.shared.dataTask(with: req) { _, resp, _ in
            if let h = resp as? HTTPURLResponse, h.statusCode == 200 { ok = true }
            sem.signal()
        }.resume()
        _ = sem.wait(timeout: .now() + 2.5)
        return ok
    }

    func startServer() {
        guard let res = Bundle.main.resourcePath else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: res + "/node")
        p.arguments = ["node_modules/tsx/dist/cli.mjs", "server/index.ts"]
        p.currentDirectoryURL = URL(fileURLWithPath: res + "/app")

        var env = ProcessInfo.processInfo.environment
        env["PORT"] = port
        env["CRUSH_OPEN_BROWSER"] = "0"
        env["CRUSH_CONFIG_PATH"] = appSupportDir().appendingPathComponent("model.json").path
        p.environment = env

        let logURL = appSupportDir().appendingPathComponent("server.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        if let fh = try? FileHandle(forWritingTo: logURL) {
            p.standardOutput = fh
            p.standardError = fh
        }

        do {
            try p.run()
            server = p
        } catch {
            showError("无法启动本地服务：\(error.localizedDescription)")
        }
    }

    func waitForServer(_ attempts: Int) {
        if healthOK() {
            webView.load(URLRequest(url: URL(string: baseURL)!))
            return
        }
        if attempts <= 0 {
            showError("本地服务启动超时。\n日志：\(appSupportDir().appendingPathComponent("server.log").path)")
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.waitForServer(attempts - 1)
        }
    }

    func showError(_ msg: String) {
        let html = """
        <html><body style="font-family:-apple-system;padding:40px;font-size:15px;line-height:1.7">
        <h2>启动失败</h2><p>\(msg.replacingOccurrences(of: "\n", with: "<br>"))</p></body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
