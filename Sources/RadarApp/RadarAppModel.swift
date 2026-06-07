import AppKit
import Foundation
import RadarCore

@MainActor
final class RadarAppModel: ObservableObject {
    @Published private(set) var items: [BriefingItem] = []
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var statusMessage = "Starting Radar..."
    @Published private(set) var sourceFailures: [String] = []

    private var repository: RadarRepository?
    private var coordinator: RefreshCoordinator?
    private var scheduleTask: Task<Void, Never>?
    private var lastRefreshStartedAt: Date?
    private var hasStarted = false

    init() {
        do {
            let databaseURL = try RadarRepository.applicationSupportURL()
            let repository = try RadarRepository(databaseURL: databaseURL)
            let defaults = UserDefaults.standard
            let endpointString = defaults.string(forKey: "ollamaEndpoint")
                ?? "http://localhost:11434"
            let model = defaults.string(forKey: "ollamaModel") ?? "gemma3:4b"
            let endpoint = URL(string: endpointString)
                ?? URL(string: "http://localhost:11434")!
            let summarizer = FallbackSummarizationProvider(
                primary: OllamaSummarizationProvider(endpoint: endpoint, model: model)
            )

            self.repository = repository
            self.coordinator = RefreshCoordinator(
                repository: repository,
                summarizer: summarizer
            )
        } catch {
            statusMessage = "Database error: \(error.localizedDescription)"
        }
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        scheduleTask = Task { [weak self] in
            guard let self else { return }
            await loadLatestBriefing()
            await refresh(respectCooldown: false)

            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(7_200))
                } catch {
                    return
                }
                await refresh(respectCooldown: false)
            }
        }
    }

    func refreshNow() {
        Task {
            await refresh(respectCooldown: true)
        }
    }

    func open(_ item: BriefingItem) {
        NSWorkspace.shared.open(item.url)
        guard let repository else { return }

        Task {
            try? await repository.setRead(true, briefingItemID: item.id)
        }
    }

    func toggleSaved(_ item: BriefingItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isSaved.toggle()
        let isSaved = items[index].isSaved

        guard let repository else { return }
        Task {
            try? await repository.setSaved(isSaved, briefingItemID: item.id)
        }
    }

    private func loadLatestBriefing() async {
        guard let repository else { return }
        do {
            let storedItems = try await repository.latestBriefing()
            if !storedItems.isEmpty {
                items = storedItems
                statusMessage = "\(storedItems.count) signals from the last brief"
            }
        } catch {
            statusMessage = "Could not load the last brief: \(error.localizedDescription)"
        }
    }

    private func refresh(respectCooldown: Bool) async {
        guard let coordinator, !isRefreshing else { return }

        let now = Date()
        if
            respectCooldown,
            let lastRefreshStartedAt,
            now.timeIntervalSince(lastRefreshStartedAt) < 5 * 60
        {
            statusMessage = "Manual refresh is available every 5 minutes."
            return
        }

        isRefreshing = true
        lastRefreshStartedAt = now
        statusMessage = "Checking \(DefaultSources.all.count) trusted sources..."
        defer { isRefreshing = false }

        do {
            let report = try await coordinator.refresh(sources: DefaultSources.all, now: now)
            items = report.briefingItems
            lastUpdated = report.completedAt
            sourceFailures = report.failures

            if report.briefingItems.isEmpty {
                statusMessage = "No signals passed the current threshold."
            } else if report.failures.isEmpty {
                statusMessage = "\(report.briefingItems.count) signals from \(report.successfulSourceCount) sources"
            } else {
                statusMessage = "\(report.briefingItems.count) signals; \(report.failures.count) sources failed"
            }
        } catch {
            statusMessage = "Refresh failed: \(error.localizedDescription)"
        }
    }
}
