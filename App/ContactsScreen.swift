import SwiftUI
import Contacts
import UIKit

struct Persona: Identifiable {
    let id: String
    let name: String
    let phone: String
    let image: Data?

    var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "#" : String(trimmed.prefix(1)).uppercased()
    }

    var digits: String {
        phone.filter { $0.isNumber }
    }

    var telURL: URL? {
        URL(string: "tel://\(digits)")
    }
}

@MainActor
final class ContactsModel: ObservableObject {
    @Published var items: [Persona] = []
    @Published var status: CNAuthorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    @Published var loading = false

    private let store = CNContactStore()

    func prepare() async {
        if status == .notDetermined {
            let granted: Bool = await withCheckedContinuation { continuation in
                store.requestAccess(for: .contacts) { ok, _ in
                    continuation.resume(returning: ok)
                }
            }
            status = granted ? .authorized : .denied
        }
        if status == .authorized && items.isEmpty {
            load()
        }
    }

    func load() {
        loading = true
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor,
            CNContactOrganizationNameKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var collected: [Persona] = []
        do {
            try store.enumerateContacts(with: request) { contact, _ in
                guard let number = contact.phoneNumbers.first?.value.stringValue, !number.isEmpty else { return }
                let formatted = CNContactFormatter.string(from: contact, style: .fullName)
                let base = (formatted?.isEmpty == false ? formatted! : contact.organizationName)
                collected.append(Persona(
                    id: contact.identifier,
                    name: base.isEmpty ? number : base,
                    phone: number,
                    image: contact.thumbnailImageData
                ))
            }
        } catch {
            collected = []
        }
        items = collected.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        loading = false
    }
}

struct ContactsScreen: View {
    @EnvironmentObject private var session: MAXWebSession
    @StateObject private var model = ContactsModel()
    @State private var query = ""
    @State private var selected: Persona?
    @State private var toast: String?

    private var filtered: [Persona] {
        guard !query.isEmpty else { return model.items }
        return model.items.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.phone.contains(query)
        }
    }

    private var groups: [(key: String, people: [Persona])] {
        Dictionary(grouping: filtered) { String($0.name.uppercased().prefix(1)) }
            .map { (key: $0.key, people: $0.value.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) }
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()

                if model.status == .authorized || model.status == .limited {
                    list
                } else {
                    permissionState
                }

                if let toast {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .glassCard(18)
                            .padding(.bottom, 110)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    .allowsHitTesting(false)
                }
            }
            .navigationTitle("Контакты")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $query, prompt: "Имя или номер")
            .sheet(item: $selected) { persona in
                ContactSheet(persona: persona) { message in
                    show(toast: message)
                } onOpenChat: {
                    selected = nil
                    withAnimation { }
                    session.loadIfNeeded()
                }
            }
            .task { await model.prepare() }
        }
    }

    private var list: some View {
        List {
            ForEach(groups, id: \.key) { group in
                Section(group.key) {
                    ForEach(group.people) { persona in
                        Button {
                            Haptics.soft()
                            selected = persona
                        } label: {
                            PersonRow(persona: persona)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .contextMenu {
                            Button {
                                if let url = persona.telURL { UIApplication.shared.open(url) }
                            } label: {
                                Label("Позвонить", systemImage: "phone.fill")
                            }
                            Button {
                                UIPasteboard.general.string = persona.phone
                                show(toast: "Номер скопирован")
                            } label: {
                                Label("Скопировать номер", systemImage: "doc.on.doc")
                            }
                            Button {
                                session.loadIfNeeded()
                            } label: {
                                Label("Открыть MAX", systemImage: "bubble.left.fill")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if filtered.isEmpty && !model.loading {
                ContentUnavailableView("Ничего не найдено", systemImage: "person.crop.circle.badge.questionmark", description: Text("Попробуйте другой запрос"))
            }
        }
    }

    private var permissionState: some View {
        VStack(spacing: 18) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(Theme.accent)

            Text("Контакты закрыты")
                .font(.title3.weight(.semibold))

            Text("Разрешите доступ, чтобы видеть людей рядом и быстро начинать чаты в MAX.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            Button {
                if model.status == .denied || model.status == .restricted {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } else {
                    Task { await model.prepare() }
                }
            } label: {
                Text(model.status == .denied ? "Открыть настройки" : "Разрешить доступ")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 26)
                    .padding(.vertical, 13)
                    .background(Theme.brand, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(32)
        .frame(maxWidth: 330)
        .glassCard(30)
    }

    private func show(toast message: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { toast = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
            withAnimation(.easeOut(duration: 0.3)) { toast = nil }
        }
    }
}

private struct PersonRow: View {
    let persona: Persona

    var body: some View {
        HStack(spacing: 14) {
            avatar

            VStack(alignment: .leading, spacing: 3) {
                Text(persona.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(persona.phone)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "bubble.left")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var avatar: some View {
        Group {
            if let data = persona.image, let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Theme.seedGradient(persona.name)
                    Text(persona.initial)
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1))
    }
}

private struct ContactSheet: View {
    let persona: Persona
    let onToast: (String) -> Void
    let onOpenChat: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Capsule()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 36, height: 5)
                .padding(.top, 10)

            HStack(spacing: 14) {
                ZStack {
                    Theme.seedGradient(persona.name)
                    Text(persona.initial)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .frame(width: 62, height: 62)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(persona.name)
                        .font(.title3.weight(.semibold))
                    Text(persona.phone)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.horizontal, 22)

            VStack(spacing: 10) {
                action("Написать в MAX", icon: "bubble.left.and.bubble.right.fill", tint: Theme.accent) {
                    UIPasteboard.general.string = persona.digits
                    onToast("Номер скопирован — найдите чат в MAX")
                    onOpenChat()
                    dismiss()
                }

                action("Позвонить", icon: "phone.fill", tint: Color(hex: 0x2FD07A)) {
                    if let url = persona.telURL { UIApplication.shared.open(url) }
                    dismiss()
                }

                action("Скопировать номер", icon: "doc.on.doc.fill", tint: Color(hex: 0x3FA9FF)) {
                    UIPasteboard.general.string = persona.phone
                    onToast("Номер скопирован")
                    dismiss()
                }
            }
            .padding(.horizontal, 18)

            Spacer(minLength: 6)
        }
        .presentationDetents([.height(360)])
        .presentationDragIndicator(.hidden)
    }

    private func action(_ title: String, icon: String, tint: Color, perform: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            perform()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26)

                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .glassCard(16)
        }
        .buttonStyle(.plain)
    }
}
