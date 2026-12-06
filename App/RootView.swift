import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var session: MAXWebSession
    @State private var showSettings = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.systemBackground).ignoresSafeArea()

            MAXWebView(session: session)
                .ignoresSafeArea(.keyboard)

            if session.isLoading {
                ProgressBar(value: session.progress)
            }

            if let failure = session.failure {
                Color(.systemBackground).ignoresSafeArea()
                ConnectionView(text: failure) {
                    Haptics.tap()
                    session.reload()
                }
            }

            Button {
                Haptics.soft()
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.15), lineWidth: 1))
            }
            .padding(.top, 2)
            .padding(.trailing, 8)
            .opacity(0.85)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CustomTabBar(selection: Binding(
                get: { session.activeTab },
                set: { session.select($0) }
            ))
            .padding(.horizontal, 16)
            .padding(.bottom, 2)
        }
        .sheet(isPresented: $showSettings) {
            SettingsScreen()
                .presentationDetents([.medium, .large])
        }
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
        .frame(maxHeight: .infinity, alignment: .top)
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

            Text("Проверьте интернет и попробуйте снова.")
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
    }
}
