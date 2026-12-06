import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: MAXWebSession
    @AppStorage("maxair.onboarded") private var onboarded = false
    @AppStorage("maxair.tab") private var storedTab = 0
    @State private var tab = 0
    @State private var showSignOut = false

    var body: some View {
        TabView(selection: $tab) {
            ChatsScreen()
                .tabItem { Label("Чаты", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(0)

            ContactsScreen()
                .tabItem { Label("Контакты", systemImage: "person.crop.circle.fill") }
                .tag(1)

            SettingsScreen(onSignOut: { showSignOut = true })
                .tabItem { Label("Настройки", systemImage: "slider.horizontal.3") }
                .tag(2)
        }
        .tint(Theme.accent)
        .fullScreenCover(isPresented: Binding(
            get: { !onboarded },
            set: { if !$0 { onboarded = true } }
        )) {
            OnboardingView(done: Binding(
                get: { onboarded },
                set: { value in
                    onboarded = value
                    if value { tab = 0 }
                }
            ))
        }
        .confirmationDialog("Выйти из аккаунта MAX?", isPresented: $showSignOut, titleVisibility: .visible) {
            Button("Выйти", role: .destructive) {
                Haptics.warning()
                session.signOut { }
                storedTab = 0
                tab = 0
            }
            Button("Отмена", role: .cancel) { }
        } message: {
            Text("Сессия и кэш на этом устройстве будут очищены. Пароль нигде не хранится.")
        }
        .onAppear { tab = storedTab }
        .onChange(of: tab) { _, value in storedTab = value }
    }
}
