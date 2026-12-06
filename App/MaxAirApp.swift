import SwiftUI
import UIKit
import LocalAuthentication

@main
struct MaxAirApp: App {
    @StateObject private var session = MAXWebSession.shared
    @AppStorage("maxair.theme") private var theme = "system"
    @AppStorage("maxair.faceid") private var faceID = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var locked = false

    private var scheme: ColorScheme? {
        switch theme {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                    .environmentObject(session)

                if locked {
                    LockScreen {
                        locked = false
                    }
                    .transition(.opacity)
                }
            }
            .preferredColorScheme(scheme)
            .onChange(of: scenePhase) { _, phase in
                guard faceID else { return }
                if phase == .background {
                    locked = true
                }
            }
        }
    }
}

struct LockScreen: View {
    let unlock: () -> Void
    @State private var pulse = false

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Theme.brand)
                        .frame(width: 84, height: 84)
                        .shadow(color: Theme.accent.opacity(pulse ? 0.7 : 0.25), radius: pulse ? 30 : 14)

                    Image(systemName: "faceid")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white)
                }

                Text("MAX Air заблокирован")
                    .font(.title3.weight(.semibold))

                Button {
                    let context = LAContext()
                    context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Разблокировать чаты") { ok, _ in
                        if ok { DispatchQueue.main.async { unlock() } }
                    }
                } label: {
                    Text("Разблокировать")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 28)
                        .padding(.vertical, 13)
                        .background(Theme.brand, in: Capsule())
                        .foregroundStyle(.white)
                }
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulse = true }
            let context = LAContext()
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Разблокировать чаты") { ok, _ in
                if ok { DispatchQueue.main.async { unlock() } }
            }
        }
    }
}
