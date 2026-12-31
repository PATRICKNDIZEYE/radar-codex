import Foundation

public struct RelevanceScorer: Sendable {
    public var minimumScore: Int

    private let topicKeywords = [
        "claude", "sonnet", "opus", "gpt", "openai", "gemini", "llama",
        "mistral", "qwen", "agent", "coding", "context window", "benchmark",
        "nvidia", "amd", "rwanda", "kigali", "africa", "startup",
        "mobile money", "digital id"
    ]

    private let eventKeywords = [
        "release", "released", "launch", "launched", "new model", "api change",
        "pricing", "earnings", "funding", "acquisition", "vulnerability",
        "breach", "exploit", "zero-day", "security advisory", "deprecated"
    ]

    private let noiseKeywords = [
        "celebrity", "drama", "sports", "football", "basketball",
        "entertainment", "social media controversy", "viral"
    ]

    public init(minimumScore: Int = 12) {
        self.minimumScore = minimumScore
    }

    private static func matchCount(of keywords: [String], in text: String) -> Int {
        keywords.reduce(0) { count, keyword in
            count + (containsWholePhrase(keyword, in: text) ? 1 : 0)
        }
    }

    private static func containsWholePhrase(_ phrase: String, in text: String) -> Bool {
        var searchStart = text.startIndex
        while let range = text.range(of: phrase, options: [.literal], range: searchStart..<text.endIndex) {
            let beforeOK = range.lowerBound == text.startIndex
                || !isWordCharacter(text[text.index(before: range.lowerBound)])
            let afterOK = range.upperBound == text.endIndex
                || !isWordCharacter(text[range.upperBound])
            if beforeOK && afterOK {
                return true
            }
            searchStart = text.index(after: range.lowerBound)
        }
        return false
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }

    public func score(
        _ article: Article,
        source: Source,
        now: Date = Date(),
        corroboratingSourceCount: Int = 1,
        userPreference: Int = 0
    ) -> ScoredArticle {
        let text = "\(article.title) \(article.rawSummary ?? "")".lowercased()
        let sourceTrust = source.trustScore >= 8 ? 10 : source.trustScore
        let topicMatches = Self.matchCount(of: topicKeywords, in: text)
        let eventMatches = Self.matchCount(of: eventKeywords, in: text)
        let noiseMatches = Self.matchCount(of: noiseKeywords, in: text)

        let age = now.timeIntervalSince(article.publishedAt ?? article.fetchedAt)
        let freshness: Int
        if age <= 6 * 60 * 60 {
            freshness = 4
        } else if age <= 24 * 60 * 60 {
            freshness = 2
        } else {
            freshness = 0
        }

        let breakdown = ScoreBreakdown(
            sourceTrust: sourceTrust,
            topicMatch: min(topicMatches * 4, 12),
            eventMatch: min(eventMatches * 5, 15),
            freshness: freshness,
            crossSourceConfirmation: corroboratingSourceCount > 1 ? 3 : 0,
            userPreference: min(max(userPreference, -10), 10),
            noisePenalty: min(noiseMatches * 10, 20)
        )

        return ScoredArticle(article: article, breakdown: breakdown)
    }

    public func candidates(
        from articles: [Article],
        sources: [UUID: Source],
        now: Date = Date()
    ) -> [ScoredArticle] {
        articles
            .compactMap { article -> ScoredArticle? in
                guard let source = sources[article.sourceID] else { return nil }
                let articleDate = article.publishedAt ?? article.fetchedAt
                let age = now.timeIntervalSince(articleDate)
                guard age >= -5 * 60, age <= 72 * 60 * 60 else { return nil }

                let scored = score(article, source: source, now: now)
                return scored.score >= minimumScore ? scored : nil
            }
            .sorted {
                if $0.score == $1.score {
                    return ($0.article.publishedAt ?? $0.article.fetchedAt)
                        > ($1.article.publishedAt ?? $1.article.fetchedAt)
                }
                return $0.score > $1.score
            }
    }
}
