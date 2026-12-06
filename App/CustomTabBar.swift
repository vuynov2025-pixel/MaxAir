import SwiftUI

struct CustomTabBar: View {
    @Binding var selection: MAXTab
    @Namespace private var lens

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MAXTab.allCases) { tab in
                item(for: tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background {
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.10), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.42), .white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.22), radius: 20, y: 10)
        }
        .frame(height: 62)
    }

    private func item(for tab: MAXTab) -> some View {
        let selected = selection == tab
        return Button {
            Haptics.soft()
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if selected {
                        Circle()
                            .fill(Theme.brand)
                            .matchedGeometryEffect(id: "lens", in: lens)
                            .frame(width: 32, height: 32)
                            .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 1))
                            .shadow(color: Theme.accent.opacity(0.55), radius: 10, y: 4)
                    }

                    Image(systemName: selected ? tab.icon : tab.iconOutline)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.6))
                }
                .frame(height: 32)

                Text(tab.title)
                    .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
