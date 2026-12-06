import SwiftUI
import LocalAuthentication

struct SettingsScreen: View {
    let onSignOut: () -> Void

    @EnvironmentObject private var session: MAXWebSession
    @AppStorage("maxair.theme") private var theme = "system"
    @AppStorage("maxair.faceid") private var faceID = false
    @State private var toast: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()

                ScrollView {
                    VStack(spacing: 16) {
                        header

                        card(title: "Оформление") {
                            Picker("Тема", selection: $theme) {
                                Text("Системная").tag("system")
                                Text("Светлая").tag("light")
                                Text("Тёмная").tag("dark")
                            }
                            .pickerStyle(.segmented)
                        }

                        card(title: "Безопасность") {
                            Toggle(isOn: Binding(
                                get: { faceID },
                                set: { value in
                                    if value {
                                        Task { await enableFaceID() }
                                    } else {
                                        faceID = false
                                    }
                                }
                            )) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Face ID при возврате")
                                        .font(.subheadline.weight(.medium))
                                    Text("Экран блокируется, когда приложение уходит в фон")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .tint(Theme.accent)
                        }

                        card(title: "Данные") {
                            row(title: "Обновить клиент", icon: "arrow.clockwise", tint: Theme.accent) {
                                session.reload()
                                toast = "Обновляю MAX"
                            }
                            Divider().opacity(0.5)
                            row(title: "Очистить кэш", icon: "trash", tint: Color(hex: 0x3FA9FF)) {
                                session.clearCache()
                                toast = "Кэш очищен"
                            }
                            Divider().opacity(0.5)
                            row(title: "Выйти из MAX", icon: "rectangle.portrait.and.arrow.right", tint: Color(hex: 0xFF5A5A)) {
                                onSignOut()
                            }
                        }

                        card(title: "О приложении") {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Версия")
                                        .font(.subheadline)
                                    Spacer()
                                    Text("1.0 (1)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Text("MAX Air — неофициальная альтернативная оболочка. Вход, переписка и звонки идут через серверы MAX (web.max.ru); приложение не хранит ваш пароль.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 110)
                }
                .scrollIndicators(.hidden)

                if let toast {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .glassCard(18)
                            .padding(.bottom, 110)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.large)
            .animation(.easeInOut(duration: 0.25), value: toast)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.brand)
                Text("M")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: 64, height: 64)
            .shadow(color: Theme.accent.opacity(0.45), radius: 16, y: 8)

            VStack(alignment: .leading, spacing: 3) {
                Text("MAX Air")
                    .font(.title3.weight(.bold))
                Text("Аккаунт MAX на этом устройстве")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(18)
        .glassCard(26)
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(16)
            .glassCard(22)
        }
    }

    private func row(title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private func enableFaceID() async {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            toast = "Face ID недоступен"
            faceID = false
            return
        }
        do {
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Защитить переписку MAX")
            faceID = ok
            if ok { Haptics.success() }
        } catch {
            faceID = false
        }
    }
}
