import RadarCore
import SwiftUI

struct RadarMenuView: View {
    @EnvironmentObject private var model: RadarAppModel
    @Environment(\.openSettings) private var openSettings
    @State private var selectedCategory: RadarCore.Category?

    private var visibleItems: [BriefingItem] {
        guard let selectedCategory else { return model.items }
        return model.items.filter { $0.category == selectedCategory }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            categoryPicker
            content
            Divider()
            footer
        }
        .frame(width: 500, height: 650)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "bolt.fill")
                .font(.title2)
                .foregroundStyle(.yellow)

            VStack(alignment: .leading, spacing: 2) {
                Text("Radar Brief")
                    .font(.headline)
                Text(model.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if model.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            } else {
                Button {
                    model.refreshNow()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh now")
            }
        }
        .padding(16)
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterButton(title: "Top", category: nil)
                ForEach(RadarCore.Category.allCases, id: \.self) { category in
                    filterButton(title: category.displayName, category: category)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var content: some View {
        if visibleItems.isEmpty {
            ContentUnavailableView {
                Label("No Signals", systemImage: "scope")
            } description: {
                Text(model.isRefreshing ? "Radar is checking sources." : "Nothing passed the relevance threshold.")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(visibleItems) { item in
                        BriefingCard(item: item)
                            .environmentObject(model)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private var footer: some View {
        HStack {
            if let lastUpdated = model.lastUpdated {
                Text("Updated \(lastUpdated, style: .relative) ago")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Local-first intelligence")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Settings") {
                openSettings()
            }
            .buttonStyle(.borderless)

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
        }
        .padding(12)
    }

    private func filterButton(title: String, category: RadarCore.Category?) -> some View {
        Button(title) {
            selectedCategory = category
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(selectedCategory == category ? .accentColor : .secondary)
    }
}

private struct BriefingCard: View {
    @EnvironmentObject private var model: RadarAppModel
    let item: BriefingItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.importance.rawValue.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(importanceColor)

                Text(item.category.displayName.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Text(item.sourceName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(item.title)
                .font(.headline)
                .lineLimit(2)

            Text(item.whyItMatters)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)

            HStack {
                Label(item.suggestedAction.displayName, systemImage: actionIcon)
                    .font(.caption.weight(.medium))

                Spacer()

                Button {
                    model.toggleSaved(item)
                } label: {
                    Image(systemName: item.isSaved ? "bookmark.fill" : "bookmark")
                }
                .buttonStyle(.borderless)
                .help(item.isSaved ? "Remove saved item" : "Save item")

                Button("Open") {
                    model.open(item)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08))
        )
    }

    private var importanceColor: Color {
        switch item.importance {
        case .low: .secondary
        case .medium: .blue
        case .high: .orange
        case .urgent: .red
        }
    }

    private var actionIcon: String {
        switch item.suggestedAction {
        case .ignore: "eye.slash"
        case .readLater: "book"
        case .useToday: "hammer"
        case .opportunity: "lightbulb"
        case .financialWatch: "chart.line.uptrend.xyaxis"
        case .toolUpdate: "wrench.and.screwdriver"
        case .urgent: "exclamationmark.triangle"
        }
    }
}
