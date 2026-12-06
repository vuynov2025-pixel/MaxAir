import SwiftUI

struct ChatsScreen: View {
    @EnvironmentObject private var session: MAXWebSession
    @Environment(\.colorScheme) private var scheme
    @State private var showMenu = false

    var body: some View {
        ZStack(alignment: .top) {
            MAXWebView(session: session)
                .ignoresSafeArea(edges: .bottom)

            if session.isLoading {
                ProgressBar(value: session.progress)
                    .transition(.opacity)
            }

            if let failure = session.failure {
                ConnectionView(text: failure) {
                    Haptics.tap()
                    session.reload()
                }
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            HStack {
                Spacer()
                Button {
                    Haptics.soft()
                    showMenu = true
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1))
                }
                .confirmationDialog("MAX Air", isPresented: $showMenu, titleVisibility: .visible) {
                    Button("Обновить") { session.reload() }
                    Button("Открыть в Safari") {
                        UIApplication.shared.open(MAXWebSession.home)
                    }
                    Button("Очистить кэш") {
                        session.clearCache()
                        Haptics.success()
                    }
                    Button("Отмена", role: .cancel) { }
                }
            }
            .padding(.top, 6)
            .padding(.trailing, 16)
        }
        .animation(.easeInOut(duration: 0.25), value: session.isLoading)
        .animation(.easeInOut(duration: 0.25), value: session.failure)
        .onAppear { session.loadIfNeeded() }
    }
}

private struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.clear)
                Capsule()
                    .fill(Theme.brand)
                    .frame(width: max(28, proxy.size.width * min(max(value, 0.04), 1)), height: 3)
                    .animation(.easeOut(duration: 0.25), value: value)
            }
        }
        .frame(height: 3)
        .allowsHitTesting(false)
    }
}

struct ConnectionView: View {
    let text: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accent)

            Text(text)
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("Проверьте интернет или попробуйте снова.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button(action: retry) {
                Text("Повторить")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 26)
                    .padding(.vertical, 12)
                    .background(Theme.brand, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(30)
        .frame(maxWidth: 320)
        .glassCard(30)
        .padding(.horizontal, 32)
    }
}
