import WebKit

/// Serves files from the app bundle for `spellthings://app/<path>`.
///
/// Using a custom origin rather than `file://` means localStorage keeps each child's
/// progress, and `fetch('speech-worker.js')` works.
@MainActor
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "spellthings"
    static let startURL = URL(string: "\(scheme)://app/index.html")!

    private static let types: [String: String] = [
        "html": "text/html", "js": "text/javascript", "css": "text/css", "json": "application/json",
        "png": "image/png", "jpg": "image/jpeg", "svg": "image/svg+xml", "wasm": "application/wasm",
        "woff2": "font/woff2", "pdf": "application/pdf",
    ]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let name = String(path.dropFirst())
        guard !name.contains(".."),
              let fileURL = Bundle.main.resourceURL?.appendingPathComponent(name),
              let data = try? Data(contentsOf: fileURL) else {
            task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!)
            task.didFinish()
            return
        }
        let mime = Self.types[fileURL.pathExtension.lowercased()] ?? "application/octet-stream"
        let headers = [
            "Content-Type": mime.hasPrefix("text/") ? "\(mime); charset=utf-8" : mime,
            "Content-Length": String(data.count),
            "Cache-Control": "no-cache",
        ]
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
