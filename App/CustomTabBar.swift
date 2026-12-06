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
        .padding(.vertical, 6)
        .background {
            ZStack {
                Capsule()
                    .fill(.ultraThinMaterial)
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.4), .white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: .black.opacity(0.22), radius: 22, y: 10)
        }
    }

    private func item(for tab: MAXTab) -> some View {
        let selected = selection == tab
        return Button {
            Haptics.soft()
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                selection = tab
            }
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if selected {
                        Circle()
                            .fill(Theme.brand)
                            .matchedGeometryEffect(id: "lens", in: lens)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .strokeBorder(.white.opacity(0.45), lineWidth: 1)
                            )
                            .shadow(color: Theme.accent.opacity(0.55), radius: 10, y: 4)
                            .scaleEffect(selected ? 1 : 0.8)
                    }

                    Image(systemName: selected ? tab.icon : tab.iconOutline)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.65))
                        .symbolEffect(.bounce, value: selected)
                }
                .frame(height: 34)

                Text(tab.title)
                    .font(.system(size: 10, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
