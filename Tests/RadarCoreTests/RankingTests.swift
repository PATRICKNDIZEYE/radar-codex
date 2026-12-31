import Foundation
import RadarCore
import Testing

struct RankingTests {
    private let source = Source(
        name: "Official AI Source",
        feedURL: URL(string: "https://example.com/feed")!,
        category: .aiModels,
        trustScore: 10
    )

    @Test
    func highSignalReleasePassesThreshold() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let article = Article(
            title: "New GPT coding agent API released with larger context window",
            url: URL(string: "https://example.com/release")!,
            source: source,
            publishedAt: now.addingTimeInterval(-60 * 60),
            rawSummary: "The model changes API pricing and coding benchmarks."
        )

        let scored = RelevanceScorer().score(article, source: source, now: now)

        #expect(scored.score >= 12)
        #expect(scored.breakdown.topicMatch > 0)
        #expect(scored.breakdown.eventMatch > 0)
        #expect(scored.breakdown.freshness == 4)
    }

    @Test
    func noisePenaltyReducesScore() {
        let article = Article(
            title: "Celebrity social media controversy goes viral",
            url: URL(string: "https://example.com/noise")!,
            source: source,
            publishedAt: Date(),
            rawSummary: "Entertainment drama."
        )

        let scored = RelevanceScorer().score(article, source: source)

        #expect(scored.breakdown.noisePenalty > 0)
        #expect(scored.score < 12)
    }

    @Test
    func excludesArticlesOlderThanSeventyTwoHours() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let article = Article(
            title: "New GPT coding model released",
            url: URL(string: "https://example.com/old-release")!,
            source: source,
            publishedAt: now.addingTimeInterval(-73 * 60 * 60),
            rawSummary: "A major API change for coding agents."
        )

        let candidates = RelevanceScorer().candidates(
            from: [article],
            sources: [source.id: source],
            now: now
        )

        #expect(candidates.isEmpty)
    }

    @Test
    func deduplicatesTrackingURLsAndMatchingContent() {
        let first = Article(
            title: "A model release",
            url: URL(string: "https://example.com/story?utm_source=mail")!,
            source: source,
            publishedAt: Date(),
            rawSummary: "Same summary"
        )
        let second = Article(
            title: "A model release",
            url: URL(string: "https://example.com/story")!,
            source: source,
            publishedAt: Date().addingTimeInterval(-60),
            rawSummary: "Same summary"
        )

        let result = Deduplicator().deduplicate([second, first])

        #expect(result.count == 1)
        #expect(result[0].canonicalURL == "https://example.com/story")
    }

    @Test
    func matchesKeywordsOnWordBoundaries() {
        let article = Article(
            title: "Octopus encoding study examines antiviral reagent",
            url: URL(string: "https://example.com/biology")!,
            source: source,
            publishedAt: Date(),
            rawSummary: "A marine biology note about reef chemistry."
        )

        let scored = RelevanceScorer().score(article, source: source)

        #expect(scored.breakdown.topicMatch == 0)
        #expect(scored.breakdown.eventMatch == 0)
        #expect(scored.breakdown.noisePenalty == 0)
    }
}
