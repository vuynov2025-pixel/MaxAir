import SwiftUI

struct AuthSheet: View {
    enum Step {
        case phone
        case code
        case qr
    }

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: MAXWebSession
    @State private var step: Step = .phone
    @State private var phone = ""
    @State private var code = ""
    @State private var frame = 0
    @FocusState private var focus: Bool

    private static let hints = [
        "Номер, код из СМС или QR — прямо в окне MAX",
        "Если включена двухфакторка, MAX попросит её сам",
        "Код придёт в СМС; ничего не отправляется третьим лицам",
        "Сессию можно закрыть в Настройках → Выйти из MAX"
    ]

    var body: some View {
        ZStack {
            AuroraBackground()

            ScrollView {
                VStack(spacing: 22) {
                    capsule

                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Theme.brand)
                            .frame(width: 76, height: 76)
                            .shadow(color: Theme.accent.opacity(0.5), radius: 22, y: 10)

                        Image(systemName: step == .qr ? "qrcode" : "lock.open.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(.white)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .padding(.top, 18)

                    Text("Вход в MAX")
                        .font(.system(size: 28, weight: .bold, design: .rounded))

                    Text(Self.hints[frame])
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.4), value: frame)

                    Picker("Способ", selection: $step) {
                        Text("Номер").tag(Step.phone)
                        Text("Код").tag(Step.code)
                        Text("QR").tag(Step.qr)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 24)

                    Group {
                        switch step {
                        case .phone: phoneField
                        case .code: codeField
                        case .qr: qrBlock
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .trailing)))

                    Button {
                        Haptics.success()
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            session.load()
                        }
                    } label: {
                        Text("Открыть окно входа MAX")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Theme.brand, in: Capsule())
                            .foregroundStyle(.white)
                            .shadow(color: Theme.accent.opacity(0.4), radius: 16, y: 8)
                    }
                    .padding(.horizontal, 24)

                    Text("Кнопка откроет официальную страницу входа MAX. Приложение не видит и не хранит ваш пароль.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 300)
                        .padding(.bottom, 24)
                }
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 3.4, repeats: true) { _ in
                withAnimation { frame = (frame + 1) % Self.hints.count }
            }
        }
    }

    private var capsule: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.3))
            .frame(width: 40, height: 5)
            .padding(.top, 10)
    }

    private var phoneField: some View {
        HStack(spacing: 10) {
            Text("+7")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField("900 000 00 00", text: $phone)
                .keyboardType(.numberPad)
                .font(.title3.weight(.medium))
                .focused($focus)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .glassCard(20)
        .padding(.horizontal, 24)
        .onChange(of: phone) { _, value in
            phone = String(value.filter(\.isNumber).prefix(10))
        }
    }

    private var codeField: some View {
        HStack(spacing: 12) {
            ForEach(0..<6, id: \.self) { index in
                let char = codeCharacter(at: index)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(index == code.count ? Theme.accent : .white.opacity(0.14), lineWidth: 1.4)
                    )
                    .overlay(
                        Text(char)
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                    )
                    .frame(height: 58)
            }
        }
        .padding(.horizontal, 24)
        .background(
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .focused($focus)
                .opacity(0.001)
                .onChange(of: code) { _, value in
                    code = String(value.filter(\.isNumber).prefix(6))
                }
        )
        .contentShape(Rectangle())
        .onTapGesture { focus = true }
    }

    private var qrBlock: some View {
        VStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.white)
                .frame(width: 168, height: 168)
                .overlay(
                    Image(systemName: "qrcode")
                        .font(.system(size: 120, weight: .regular))
                        .foregroundStyle(Color(hex: 0x111111))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.6), lineWidth: 2)
                )
                .shadow(color: Theme.accent.opacity(0.3), radius: 20, y: 8)

            Text("Откройте MAX на другом устройстве → Настройки → Устройства → Отсканировать код")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
    }

    private func codeCharacter(at index: Int) -> String {
        let chars = Array(code)
        return index < chars.count ? String(chars[index]) : ""
    }
}
