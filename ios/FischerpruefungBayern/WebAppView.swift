import Foundation
import StoreKit
import SwiftUI
import UIKit
import WebKit

@MainActor
final class WebAppModel: ObservableObject {
    let store = StoreKitManager()
    @Published var phase: WebAppPhase = .loading

    fileprivate var reloadAction: (() -> Void)?

    func reload() {
        phase = .loading
        reloadAction?()
    }
}

enum WebAppPhase: Equatable {
    case loading
    case ready
    case failed(String)
}

struct WebAppView: UIViewRepresentable {
    @ObservedObject var model: WebAppModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.websiteDataStore = .default()
        configuration.applicationNameForUserAgent = "FischerKlarIOS/1.0"
        configuration.userContentController.add(context.coordinator, name: "fischerPurchase")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 247 / 255, green: 245 / 255, blue: 239 / 255, alpha: 1)
        context.coordinator.webView = webView
        model.store.updatedPurchaseHandler = { [weak coordinator = context.coordinator] signedTransaction, userID in
            coordinator?.emitUpdatedPurchase(signedTransaction, for: userID)
        }
        model.reloadAction = { [weak webView] in
            guard let webView else { return }
            if webView.url == nil {
                webView.load(Self.homeRequest)
            } else {
                webView.reload()
            }
        }

        webView.load(Self.homeRequest)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "fischerPurchase")
        webView.stopLoading()
        coordinator.model.reloadAction = nil
        coordinator.model.store.updatedPurchaseHandler = nil
    }

    private static let homeRequest = URLRequest(
        url: URL(string: "https://angelschule.bayern/app/?platform=ios")!,
        cachePolicy: .returnCacheDataElseLoad,
        timeoutInterval: 30
    )

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        let model: WebAppModel
        weak var webView: WKWebView?

        init(model: WebAppModel) {
            self.model = model
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "fischerPurchase",
                  let body = message.body as? [String: Any],
                  let action = body["action"] as? String else { return }

            switch action {
            case "productInfo":
                Task { await sendProductInfo() }
            case "purchaseAnnualAccess":
                guard let userID = userID(from: body) else {
                    emitInvalidAccount()
                    return
                }
                Task { await purchase(for: userID) }
            case "restoreAnnualAccess":
                guard let userID = userID(from: body) else {
                    emitInvalidAccount()
                    return
                }
                Task { await restore(for: userID) }
            default:
                break
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.phase = .ready
            Task { await sendProductInfo() }
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            showLoadError(error)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            showLoadError(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            model.phase = .loading
            webView.reload()
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            let isInternal = url.scheme == "https"
                && url.host == "angelschule.bayern"
                && (url.path == "/app" || url.path.hasPrefix("/app/"))
            if isInternal || url.scheme == "about" {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
        }

        private func showLoadError(_ error: Error) {
            let code = (error as NSError).code
            if code == NSURLErrorCancelled { return }
            let message: String
            if code == NSURLErrorNotConnectedToInternet || code == NSURLErrorNetworkConnectionLost {
                message = "Bitte prüfe deine Internetverbindung. Dein gespeicherter Lernstand bleibt erhalten."
            } else {
                message = "Die Lern-App konnte gerade nicht geladen werden. Bitte versuche es noch einmal."
            }
            model.phase = .failed(message)
        }

        private func sendProductInfo() async {
            do {
                let product = try await model.store.loadProduct()
                emit(event: "fischer:apple-product", detail: ["price": product.displayPrice])
            } catch {
                emit(event: "fischer:apple-product", detail: [:])
            }
        }

        private func userID(from body: [String: Any]) -> UUID? {
            guard let value = body["userId"] as? String else { return nil }
            return UUID(uuidString: value)
        }

        private func emitInvalidAccount() {
            emit(event: "fischer:apple-purchase-result", detail: [
                "status": "error",
                "message": "Das Lernkonto konnte nicht mit dem Apple-Kauf verbunden werden.",
            ])
        }

        private func purchase(for userID: UUID) async {
            do {
                emit(outcome: try await model.store.purchaseAnnualAccess(for: userID))
            } catch {
                emit(event: "fischer:apple-purchase-result", detail: [
                    "status": "error",
                    "message": error.localizedDescription,
                ])
            }
        }

        private func restore(for userID: UUID) async {
            do {
                emit(outcome: try await model.store.restoreAnnualAccess(for: userID))
            } catch {
                emit(event: "fischer:apple-purchase-result", detail: [
                    "status": "error",
                    "message": error.localizedDescription,
                ])
            }
        }

        fileprivate func emitUpdatedPurchase(_ signedTransaction: String, for userID: UUID) {
            emit(event: "fischer:apple-purchase-result", detail: [
                "status": "completed",
                "signedTransaction": signedTransaction,
                "userId": userID.uuidString.lowercased(),
            ])
        }

        private func emit(outcome: PurchaseOutcome) {
            switch outcome {
            case .completed(let signedTransaction):
                emit(event: "fischer:apple-purchase-result", detail: [
                    "status": "completed",
                    "signedTransaction": signedTransaction,
                ])
            case .pending:
                emit(event: "fischer:apple-purchase-result", detail: [
                    "status": "error",
                    "message": "Die Bestellung wartet noch auf die Freigabe durch Apple.",
                ])
            case .cancelled:
                emit(event: "fischer:apple-purchase-result", detail: ["status": "cancelled"])
            }
        }

        private func emit(event: String, detail: [String: Any]) {
            guard let data = try? JSONSerialization.data(withJSONObject: detail),
                  let json = String(data: data, encoding: .utf8) else { return }
            let eventName = event.replacingOccurrences(of: "'", with: "\\'")
            webView?.evaluateJavaScript(
                "window.dispatchEvent(new CustomEvent('\(eventName)', { detail: \(json) }));"
            )
        }
    }
}
