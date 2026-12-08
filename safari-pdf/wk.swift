// A window like the desktop program's on a Mac: a WKWebView that loads its pages through the custom scheme tauri://localhost,
// with the content types the program gives its files. Loads the test page and prints what it reports.
import Cocoa
import WebKit

final class Files: NSObject, WKURLSchemeHandler {
  let root: URL
  init(root: URL) { self.root = root }
  func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
    let url = task.request.url!
    var path = url.path
    if path.isEmpty || path == "/" { path = "/index.html" }
    let file = root.appendingPathComponent(String(path.dropFirst()))
    guard let data = try? Data(contentsOf: file) else {
      task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: [:])!)
      task.didFinish()
      return
    }
    let types: [String: String] = ["html": "text/html", "js": "text/javascript", "mjs": "text/javascript", "css": "text/css", "json": "application/json",
      "svg": "image/svg+xml", "wasm": "application/wasm", "png": "image/png", "pdf": "application/pdf", "gz": "application/gzip", "ttf": "font/ttf",
      "woff2": "font/woff2", "ico": "image/vnd.microsoft.icon", "txt": "text/plain"]
    let mime = types[file.pathExtension.lowercased()] ?? "text/html"
    let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": mime, "Content-Length": String(data.count), "Access-Control-Allow-Origin": "*"])!
    task.didReceive(response)
    task.didReceive(data)
    task.didFinish()
  }
  func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

final class Watch: NSObject, WKUIDelegate {}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let page = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "pdftest.html"
let config = WKWebViewConfiguration()
config.setURLSchemeHandler(Files(root: root), forURLScheme: "tauri")
let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
let web = WKWebView(frame: window.contentView!.bounds, configuration: config)
window.contentView!.addSubview(web)
window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
web.load(URLRequest(url: URL(string: "tauri://localhost/\(page)")!))
var tries = 0
Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
  tries += 1
  web.evaluateJavaScript("(() => { const o = document.getElementById('out'); return o && o.dataset.done ? o.textContent : null })()") { result, error in
    if let text = result as? String {
      print("== WKWEBVIEW RESULT ==")
      print(text)
      fflush(stdout)
      exit(0)
    }
    if tries > 200 {
      print("NO RESULT after 200 s", String(describing: error))
      fflush(stdout)
      exit(2)
    }
  }
}
app.run()
