import Foundation
import RadarCore
import Testing

struct RadarRepositoryTests {
    @Test
    func persistsAndLoadsLatestBriefing() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }

        let repository = try RadarRepository(
            databaseURL: directory.appending(path: "Radar.sqlite")
        )
        let source = DefaultSources.all[0]
        let article = Article(
            title: "GitHub releases a coding agent update",
            url: URL(string: "https://example.com/github-update")!,
            source: source,
            publishedAt: Date(),
            rawSummary: "A new API is available."
        )

        try await repository.upsertSources([source])
        let persisted = try await repository.saveArticles([article])
        let runID = try await repository.beginFetchRun(sourceCount: 1, startedAt: Date())
        let item = BriefingItem(
            articleID: persisted[0].id,
            title: article.title,
            summary: "A new API is available.",
            category: .devTools,
            importance: .high,
            whyItMatters: "It may improve coding workflows.",
            suggestedAction: .toolUpdate,
            sourceName: source.name,
            url: article.url,
            publishedAt: article.publishedAt,
            score: 30
        )

        try await repository.saveBriefing([item], runID: runID)
        try await repository.completeFetchRun(
            id: runID,
            completedAt: Date(),
            successfulSourceCount: 1,
            fetchedArticleCount: 1,
            failureCount: 0
        )

        let loaded = try await repository.latestBriefing()

        #expect(loaded.count == 1)
        #expect(loaded[0].title == article.title)
        #expect(loaded[0].score == 30)
    }
}
