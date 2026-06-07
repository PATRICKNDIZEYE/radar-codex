import Foundation

public actor RefreshCoordinator {
    private struct FetchOutcome: Sendable {
        var source: Source
        var articles: [Article]
        var error: String?
    }

    private let repository: RadarRepository
    private let feedClient: FeedClient
    private let deduplicator: Deduplicator
    private let scorer: RelevanceScorer
    private let summarizer: any SummarizationProvider
    private var isRefreshing = false

    public init(
        repository: RadarRepository,
        feedClient: FeedClient = FeedClient(),
        deduplicator: Deduplicator = Deduplicator(),
        scorer: RelevanceScorer = RelevanceScorer(),
        summarizer: any SummarizationProvider
    ) {
        self.repository = repository
        self.feedClient = feedClient
        self.deduplicator = deduplicator
        self.scorer = scorer
        self.summarizer = summarizer
    }

    public func refresh(sources: [Source], now: Date = Date()) async throws -> RefreshReport {
        guard !isRefreshing else {
            throw RefreshError.alreadyRunning
        }

        isRefreshing = true
        defer { isRefreshing = false }

        let enabledSources = sources.filter(\.isEnabled)
        try await repository.upsertSources(enabledSources)
        let runID = try await repository.beginFetchRun(
            sourceCount: enabledSources.count,
            startedAt: now
        )

        let outcomes = await fetchAll(enabledSources, fetchedAt: now)
        let failures = outcomes.compactMap { outcome in
            outcome.error.map { "\(outcome.source.name): \($0)" }
        }
        let fetchedArticles = outcomes.flatMap(\.articles)
        let recentArticles = fetchedArticles.filter {
            let age = now.timeIntervalSince($0.publishedAt ?? $0.fetchedAt)
            return age >= -5 * 60 && age <= 72 * 60 * 60
        }
        let uniqueArticles = deduplicator.deduplicate(recentArticles)
        let persistedArticles = try await repository.saveArticles(uniqueArticles)

        let sourcesByID = Dictionary(uniqueKeysWithValues: enabledSources.map { ($0.id, $0) })
        let candidates = scorer.candidates(
            from: persistedArticles,
            sources: sourcesByID,
            now: now
        )
        let selectedCandidates = diversifiedCandidates(from: candidates, limit: 15)
        let items = await createBriefing(from: selectedCandidates, createdAt: now)
        let visibleItems = Array(items.filter { $0.suggestedAction != .ignore }.prefix(10))

        try await repository.saveBriefing(visibleItems, runID: runID)
        let completedAt = Date()
        try await repository.completeFetchRun(
            id: runID,
            completedAt: completedAt,
            successfulSourceCount: outcomes.filter { $0.error == nil }.count,
            fetchedArticleCount: fetchedArticles.count,
            failureCount: failures.count
        )

        return RefreshReport(
            startedAt: now,
            completedAt: completedAt,
            sourceCount: enabledSources.count,
            successfulSourceCount: outcomes.filter { $0.error == nil }.count,
            fetchedArticleCount: fetchedArticles.count,
            candidateCount: candidates.count,
            briefingItems: visibleItems,
            failures: failures
        )
    }

    private func fetchAll(_ sources: [Source], fetchedAt: Date) async -> [FetchOutcome] {
        await withTaskGroup(of: FetchOutcome.self) { group in
            for source in sources {
                group.addTask { [feedClient] in
                    do {
                        return FetchOutcome(
                            source: source,
                            articles: try await feedClient.fetch(source, fetchedAt: fetchedAt),
                            error: nil
                        )
                    } catch {
                        return FetchOutcome(
                            source: source,
                            articles: [],
                            error: error.localizedDescription
                        )
                    }
                }
            }

            var outcomes: [FetchOutcome] = []
            for await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }
    }

    private func createBriefing(
        from candidates: [ScoredArticle],
        createdAt: Date
    ) async -> [BriefingItem] {
        var items: [BriefingItem] = []

        for candidate in candidates {
            let article = candidate.article
            do {
                let result = try await summarizer.summarize(
                    SummaryInput(
                        title: article.title,
                        sourceName: article.sourceName,
                        category: article.category,
                        excerpt: article.rawSummary ?? "",
                        score: candidate.score
                    )
                )
                items.append(
                    BriefingItem(
                        articleID: article.id,
                        title: result.title,
                        summary: result.summary,
                        category: article.category,
                        importance: result.importance,
                        whyItMatters: result.whyItMatters,
                        suggestedAction: result.action,
                        sourceName: article.sourceName,
                        url: article.url,
                        publishedAt: article.publishedAt,
                        score: candidate.score,
                        createdAt: createdAt
                    )
                )
            } catch {
                continue
            }
        }

        return items.sorted {
            if $0.importance.rank == $1.importance.rank {
                return $0.score > $1.score
            }
            return $0.importance.rank > $1.importance.rank
        }
    }

    private func diversifiedCandidates(
        from candidates: [ScoredArticle],
        limit: Int
    ) -> [ScoredArticle] {
        var selected: [ScoredArticle] = []
        var sourceCounts: [UUID: Int] = [:]
        var categoryCounts: [Category: Int] = [:]

        for candidate in candidates {
            let sourceID = candidate.article.sourceID
            let category = candidate.article.category
            guard sourceCounts[sourceID, default: 0] < 3 else { continue }
            guard categoryCounts[category, default: 0] < 5 else { continue }

            selected.append(candidate)
            sourceCounts[sourceID, default: 0] += 1
            categoryCounts[category, default: 0] += 1

            if selected.count == limit {
                break
            }
        }

        return selected
    }
}

public enum RefreshError: LocalizedError {
    case alreadyRunning

    public var errorDescription: String? {
        switch self {
        case .alreadyRunning: "A Radar refresh is already running."
        }
    }
}
