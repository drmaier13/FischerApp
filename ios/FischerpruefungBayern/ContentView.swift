import SwiftUI

struct ContentView: View {
    @StateObject private var model = WebAppModel()

    var body: some View {
        ZStack {
            Color(red: 247 / 255, green: 245 / 255, blue: 239 / 255)
                .ignoresSafeArea()
            WebAppView(model: model)

            switch model.phase {
            case .loading:
                LoadingView()
                    .transition(.opacity)
            case .failed(let message):
                ConnectionErrorView(message: message) {
                    model.reload()
                }
                .transition(.opacity)
            case .ready:
                EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.phase)
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "fish.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Color(red: 14 / 255, green: 79 / 255, blue: 72 / 255))
                .accessibilityHidden(true)
            Text("Fischerprüfung Bayern")
                .font(.title2.weight(.bold))
                .foregroundStyle(Color(red: 20 / 255, green: 49 / 255, blue: 45 / 255))
            ProgressView()
                .tint(Color(red: 14 / 255, green: 79 / 255, blue: 72 / 255))
            Text("Dein Lernstand wird geladen …")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .accessibilityElement(children: .combine)
    }
}

private struct ConnectionErrorView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(Color(red: 14 / 255, green: 79 / 255, blue: 72 / 255))
                .accessibilityHidden(true)
            Text("Verbindung unterbrochen")
                .font(.title2.weight(.bold))
                .foregroundStyle(Color(red: 20 / 255, green: 49 / 255, blue: 45 / 255))
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Erneut versuchen", action: retry)
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 14 / 255, green: 79 / 255, blue: 72 / 255))
        }
        .padding(32)
        .frame(maxWidth: 420)
        .accessibilityElement(children: .contain)
    }
}
