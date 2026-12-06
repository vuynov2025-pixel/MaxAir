import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum Theme {
    static let accent = Color(hex: 0x7C5CFF)
    static let accentDeep = Color(hex: 0x4B47FF)

    static let brand = LinearGradient(
        colors: [Color(hex: 0x9B6BFF), Color(hex: 0x5B5BFF), Color(hex: 0x3FA9FF)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let brandSoft = LinearGradient(
        colors: [Color(hex: 0x9B6BFF).opacity(0.85), Color(hex: 0x3FA9FF).opacity(0.7)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func seedGradient(_ seed: String) -> LinearGradient {
        var hash: UInt64 = 5381
        for byte in seed.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        let hue = Double(hash % 360) / 360
        return LinearGradient(
            colors: [
                Color(hue: hue, saturation: 0.55, brightness: 0.96),
                Color(hue: (hue + 0.09).truncatingRemainder(dividingBy: 1), saturation: 0.72, brightness: 0.78)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

struct GlassCard: ViewModifier {
    var radius: CGFloat = 24

    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.38), .white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.22), radius: 20, y: 10)
    }
}

extension View {
    func glassCard(_ radius: CGFloat = 24) -> some View {
        modifier(GlassCard(radius: radius))
    }
}

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme
    @State private var drift: CGFloat = 0

    var body: some View {
        ZStack {
            (scheme == .dark ? Color(hex: 0x0A0912) : Color(hex: 0xF3F1FB))
                .ignoresSafeArea()

            Circle()
                .fill(Color(hex: 0x7C5CFF).opacity(scheme == .dark ? 0.55 : 0.38))
                .frame(width: 460, height: 460)
                .blur(radius: 90)
                .offset(x: -140 + drift * 30, y: -280 + drift * 24)

            Circle()
                .fill(Color(hex: 0x3FA9FF).opacity(scheme == .dark ? 0.45 : 0.32))
                .frame(width: 420, height: 420)
                .blur(radius: 90)
                .offset(x: 150 - drift * 26, y: -120 - drift * 30)

            Circle()
                .fill(Color(hex: 0xFF6BD6).opacity(scheme == .dark ? 0.28 : 0.22))
                .frame(width: 380, height: 380)
                .blur(radius: 100)
                .offset(x: 90 + drift * 20, y: 420 + drift * 26)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                drift = 1
            }
        }
    }
}
