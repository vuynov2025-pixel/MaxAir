import SwiftUI
import UIKit

struct RootView: View {
    @State private var selection: MAXTab = .chats

    var body: some View {
        TabView(selection: $selection) {
            TabScreen(tab: .chats)
                .tag(MAXTab.chats)
                .tabItem { Label(MAXTab.chats.title, systemImage: MAXTab.chats.icon) }

            TabScreen(tab: .settings)
                .tag(MAXTab.settings)
                .tabItem { Label(MAXTab.settings.title, systemImage: MAXTab.settings.icon) }
        }
        .tint(Theme.accent)
    }
}
