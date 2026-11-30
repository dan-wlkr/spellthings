import UIKit
import WebKit

/// Full-screen web view showing the bundled spellthings app, with native touches:
/// a status bar that matches whatever is under it, swipe-from-the-left-edge to go back,
/// haptics, the share sheet for downloads, and outside links opening in Safari.
final class WebViewController: UIViewController {
    private var webView: WKWebView!
    private var statusBarStyle: UIStatusBarStyle = .lightContent

    // Swipe back
    private let backIndicator = BackIndicatorView()
    private var canGoBack = false
    private var passedThreshold = false
    private let swipeThreshold: CGFloat = 80

    // Haptics
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let selection = UISelectionFeedbackGenerator()
    private let notification = UINotificationFeedbackGenerator()

    // Downloads
    private var downloads: [ObjectIdentifier: URL] = [:]

    override var preferredStatusBarStyle: UIStatusBarStyle { statusBarStyle }

    override func loadView() {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.addUserScript(
            WKUserScript(source: NativeBridge.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        config.userContentController.add(WeakMessageHandler(self), name: NativeBridge.handlerName)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.backgroundColor = UIColor(named: "Background")
        webView.underPageBackgroundColor = UIColor(named: "Background")
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true } // Safari > Develop
        #endif
        self.webView = webView

        let container = UIView()
        container.backgroundColor = UIColor(named: "Background")
        webView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let edgePan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgePan(_:)))
        edgePan.edges = .left
        webView.addGestureRecognizer(edgePan)

        backIndicator.alpha = 0
        view.addSubview(backIndicator)

        webView.load(URLRequest(url: BundleSchemeHandler.startURL))
    }

    // MARK: Swipe from the left edge to go back

    @objc private func handleEdgePan(_ gesture: UIScreenEdgePanGestureRecognizer) {
        let dx = max(0, gesture.translation(in: view).x)
        let y = gesture.location(in: view).y

        switch gesture.state {
        case .began:
            canGoBack = false
            passedThreshold = false
            selection.prepare()
            webView.evaluateJavaScript("window.__st ? window.__st.canBack() : false") { [weak self] result, _ in
                guard let self, gesture.state == .began || gesture.state == .changed else { return }
                self.canGoBack = (result as? Bool) ?? false
                if self.canGoBack {
                    self.backIndicator.center = CGPoint(x: -BackIndicatorView.size / 2, y: y)
                    self.backIndicator.alpha = 1
                }
            }
        case .changed:
            guard canGoBack else { return }
            let progress = min(dx / swipeThreshold, 1)
            let x = -BackIndicatorView.size / 2 + (BackIndicatorView.size + 12) * progress
            backIndicator.center = CGPoint(x: x, y: y)
            let passed = dx >= swipeThreshold
            if passed != passedThreshold {
                passedThreshold = passed
                if passed { selection.selectionChanged() }
                backIndicator.setArmed(passed)
            }
        case .ended:
            let fling = gesture.velocity(in: view).x > 800 && dx > 30
            if canGoBack && (passedThreshold || fling) {
                mediumImpact.impactOccurred()
                webView.evaluateJavaScript("window.__st && window.__st.back()")
            }
            hideBackIndicator()
        default:
            hideBackIndicator()
        }
    }

    private func hideBackIndicator() {
        canGoBack = false
        passedThreshold = false
        UIView.animate(withDuration: 0.2, animations: {
            self.backIndicator.center.x = -BackIndicatorView.size / 2
            self.backIndicator.alpha = 0
        }, completion: { _ in self.backIndicator.setArmed(false) })
    }

    // MARK: Messages from the page

    fileprivate func receive(_ body: Any) {
        guard let msg = body as? [String: Any], let type = msg["type"] as? String else { return }
        switch type {
        case "statusBar":
            let style: UIStatusBarStyle = (msg["style"] as? String) == "dark" ? .darkContent : .lightContent
            if style != statusBarStyle {
                statusBarStyle = style
                UIView.animate(withDuration: 0.2) { self.setNeedsStatusBarAppearanceUpdate() }
            }
        case "haptic":
            switch msg["kind"] as? String {
            case "success": notification.notificationOccurred(.success)
            case "error": notification.notificationOccurred(.error)
            case "selection": selection.selectionChanged()
            default: lightImpact.impactOccurred()
            }
        default:
            break
        }
    }

    // MARK: Share sheet (the Paper Test answer sheet PDF)

    private var topController: UIViewController {
        var top: UIViewController = self
        while let next = top.presentedViewController { top = next }
        return top
    }

    private func share(_ file: URL) {
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        if let pop = sheet.popoverPresentationController { // iPad
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        topController.present(sheet, animated: true)
    }
}

// MARK: - Navigation and downloads

extension WebViewController: WKNavigationDelegate, WKDownloadDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        guard let url = action.request.url, let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }
        let leavesApp = ![BundleSchemeHandler.scheme, "blob", "data", "about"].contains(scheme)
        if leavesApp && (action.targetFrame?.isMainFrame ?? true) {
            // Outside links open in Safari (or Mail etc.) instead of replacing the app.
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // Reload if iOS stops the page's process while the app is in the background.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(suggestedFilename.isEmpty ? "spellthings.pdf" : suggestedFilename)
        downloads[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let file = downloads.removeValue(forKey: ObjectIdentifier(download)) { share(file) }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloads.removeValue(forKey: ObjectIdentifier(download))
    }
}

// MARK: - JavaScript alert / confirm / prompt

extension WebViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        topController.present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        topController.present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let a = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        a.addTextField { $0.text = defaultText }
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(a.textFields?.first?.text) })
        topController.present(a, animated: true)
    }
}

// MARK: - Helpers

/// Avoids a retain cycle: WKUserContentController holds its message handlers strongly.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebViewController?
    init(_ target: WebViewController) { self.target = target }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.receive(message.body)
    }
}

/// The round arrow that slides in from the left edge while swiping back.
private final class BackIndicatorView: UIView {
    static let size: CGFloat = 44
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private let arrow = UIImageView(image: UIImage(systemName: "chevron.left",
                                                   withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)))

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: Self.size, height: Self.size))
        isUserInteractionEnabled = false
        layer.cornerRadius = Self.size / 2
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)
        blur.frame = bounds
        blur.layer.cornerRadius = Self.size / 2
        blur.clipsToBounds = true
        addSubview(blur)
        arrow.tintColor = UIColor(red: 0.227, green: 0.357, blue: 1, alpha: 1) // brand blue
        arrow.center = CGPoint(x: Self.size / 2 - 1, y: Self.size / 2)
        addSubview(arrow)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setArmed(_ armed: Bool) {
        UIView.animate(withDuration: 0.15) {
            self.transform = armed ? CGAffineTransform(scaleX: 1.15, y: 1.15) : .identity
        }
    }
}
