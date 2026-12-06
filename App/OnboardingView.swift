import SwiftUI

struct OnboardingView: View {
    @Binding var done: Bool
    @State private var page = 0
    @State private var appeared = false
    @State private var glow = false

    private let pages: [OnboardPage] = [
        OnboardPage(
            icon: "bolt.horizontal.circle.fill",
            title: "MAX без лишнего",
            text: "Тот же MAX и те же серверы — только интерфейс легче и быстрее.",
            colors: [Color(hex: 0x9B6BFF), Color(hex: 0x4B47FF)]
        ),
        OnboardPage(
            icon: "lock.shield.fill",
            title: "Вход внутри MAX",
            text: "Номер, код или QR — как в обычном MAX. Пароли остаются у MAX.",
            colors: [Color(hex: 0x3FA9FF), Color(hex: 0x5B5BFF)]
        ),
        OnboardPage(
            icon: "wand.and.stars",
            title: "Меньше, но красиво",
            text: "Живые анимации, аккуратные списки и системная нижняя панель.",
            colors: [Color(hex: 0xFF6BD6), Color(hex: 0x9B6BFF)]
        )
    ]

    var body: some View {
        ZStack {
            AuroraBackground()

            VStack(spacing: 0) {
                Spacer(minLength: 40)

                ZStack {
                    RoundedRectangle(cornerRadius: 44, style: .continuous)
                        .fill(pages[page].gradient)
                        .frame(width: 168, height: 168)
                        .rotationEffect(.degrees(appeared ? 0 : -12))
                        .scaleEffect(appeared ? 1 : 0.7)
                        .shadow(color: pages[page].colors[0].opacity(glow ? 0.65 : 0.25), radius: glow ? 46 : 20)

                    Image(systemName: pages[page].icon)
                        .font(.system(size: 68, weight: .semibold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                        .scaleEffect(appeared ? 1 : 0.6)
                }
                .animation(.spring(response: 0.62, dampingFraction: 0.72), value: page)
                .padding(.bottom, 46)

                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, item in
                        VStack(spacing: 14) {
                            Text(item.title)
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .multilineTextAlignment(.center)

                            Text(item.text)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 300)
                        }
                        .padding(.horizontal, 24)
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 190)

                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Theme.accent : Color.secondary.opacity(0.28))
                            .frame(width: index == page ? 26 : 8, height: 8)
                    }
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: page)
                .padding(.top, 8)

                Spacer(minLength: 20)

                Button {
                    Haptics.soft()
                    if page < pages.count - 1 {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { page += 1 }
                    } else {
                        done = true
                    }
                } label: {
                    Text(page < pages.count - 1 ? "Дальше" : "Войти в MAX")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .background(Theme.brand, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(color: Theme.accent.opacity(0.45), radius: 18, y: 8)
                }
                .padding(.horizontal, 24)

                Button("Пропустить") {
                    done = true
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 14)
                .padding(.bottom, 10)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) { appeared = true }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { glow = true }
        }
    }
}

private struct OnboardPage {
    let icon: String
    let title: String
    let text: String
    let colors: [Color]

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
