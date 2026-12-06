import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var session: MAXWebSession
    @State private var selection: MAXTab = .chats

    var body: some View {
        TabView(selection: $selection) {
            ForEach(MAXTab.allCases) { tab in
                MAXWebView(session: session)
                    .tag(tab)
                    .tabItem {
                        Label(tab.title, systemImage: tab.icon)
                    }
            }
        }
        .tint(Theme.accent)
        .onChange(of: selection) { _, value in
            session.tap(value)
        }
        .onAppear { session.loadIfNeeded() }
    }
}
