import Foundation

public struct SummaryInput: Sendable {
    public var title: String
    public var sourceName: String
    public var category: Category
    public var excerpt: String
    public var score: Int

    public init(
        title: String,
        sourceName: String,
        category: Category,
        excerpt: String,
        score: Int
    ) {
        self.title = title
        self.sourceName = sourceName
        self.category = category
        self.excerpt = excerpt
        self.score = score
    }
}

public struct SummaryResult: Codable, Sendable {
    public var title: String
    public var importance: Importance
    public var whyItMatters: String
    public var action: ActionType
    public var summary: String
    public var keywords: [String]
    public var confidence: Double

    enum CodingKeys: String, CodingKey {
        case title
        case importance
        case whyItMatters = "why_it_matters"
        case action
        case summary
        case keywords
        case confidence
    }

    public init(
        title: String,
        importance: Importance,
        whyItMatters: String,
        action: ActionType,
        summary: String,
        keywords: [String] = [],
        confidence: Double
    ) {
        self.title = title
        self.importance = importance
        self.whyItMatters = whyItMatters
        self.action = action
        self.summary = summary
        self.keywords = keywords
        self.confidence = confidence
    }
}

public protocol SummarizationProvider: Sendable {
    func summarize(_ input: SummaryInput) async throws -> SummaryResult
}

public struct ExcerptSummarizationProvider: SummarizationProvider {
    public init() {}

    public func summarize(_ input: SummaryInput) async throws -> SummaryResult {
        let excerpt = input.excerpt.radarCollapsedWhitespace
        let summary = excerpt.isEmpty
            ? input.title
            : String(excerpt.prefix(280))

        let importance: Importance
        if input.score >= 30 {
            importance = .high
        } else if input.score >= 20 {
            importance = .medium
        } else {
            importance = .low
        }

        let action: ActionType
        switch input.category {
        case .aiModels, .devTools:
            action = .toolUpdate
        case .finance:
            action = .financialWatch
        case .africaTech, .rwanda, .startups:
            action = .opportunity
        case .cybersecurity:
            action = importance == .high ? .urgent : .readLater
        }

        return SummaryResult(
            title: input.title,
            importance: importance,
            whyItMatters: fallbackReason(for: input.category),
            action: action,
            summary: summary,
            confidence: 0.45
        )
    }

    private func fallbackReason(for category: Category) -> String {
        switch category {
        case .aiModels:
            "May affect model capabilities, costs, or AI product decisions."
        case .devTools:
            "May affect the tools and workflows used to build software."
        case .finance:
            "May signal a material market or company change worth monitoring."
        case .cybersecurity:
            "May require reviewing exposure, dependencies, or mitigations."
        case .africaTech, .rwanda, .startups:
            "May reveal a market, partnership, funding, or product opportunity."
        }
    }
}

public struct FallbackSummarizationProvider: SummarizationProvider {
    private let primary: any SummarizationProvider
    private let fallback: any SummarizationProvider

    public init(
        primary: any SummarizationProvider,
        fallback: any SummarizationProvider = ExcerptSummarizationProvider()
    ) {
        self.primary = primary
        self.fallback = fallback
    }

    public func summarize(_ input: SummaryInput) async throws -> SummaryResult {
        do {
            return try await primary.summarize(input)
        } catch {
            return try await fallback.summarize(input)
        }
    }
}

