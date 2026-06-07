import Foundation

public struct ScoreBreakdown: Codable, Equatable, Sendable {
    public var sourceTrust: Int
    public var topicMatch: Int
    public var eventMatch: Int
    public var freshness: Int
    public var crossSourceConfirmation: Int
    public var userPreference: Int
    public var noisePenalty: Int

    public var total: Int {
        sourceTrust
            + topicMatch
            + eventMatch
            + freshness
            + crossSourceConfirmation
            + userPreference
            - noisePenalty
    }

    public init(
        sourceTrust: Int = 0,
        topicMatch: Int = 0,
        eventMatch: Int = 0,
        freshness: Int = 0,
        crossSourceConfirmation: Int = 0,
        userPreference: Int = 0,
        noisePenalty: Int = 0
    ) {
        self.sourceTrust = sourceTrust
        self.topicMatch = topicMatch
        self.eventMatch = eventMatch
        self.freshness = freshness
        self.crossSourceConfirmation = crossSourceConfirmation
        self.userPreference = userPreference
        self.noisePenalty = noisePenalty
    }
}

public struct ScoredArticle: Sendable {
    public var article: Article
    public var breakdown: ScoreBreakdown

    public var score: Int { breakdown.total }

    public init(article: Article, breakdown: ScoreBreakdown) {
        self.article = article
        self.breakdown = breakdown
    }
}

public struct BriefingItem: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var articleID: UUID
    public var title: String
    public var summary: String
    public var category: Category
    public var importance: Importance
    public var whyItMatters: String
    public var suggestedAction: ActionType
    public var sourceName: String
    public var url: URL
    public var publishedAt: Date?
    public var score: Int
    public var isRead: Bool
    public var isSaved: Bool
    public var isMuted: Bool
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        articleID: UUID,
        title: String,
        summary: String,
        category: Category,
        importance: Importance,
        whyItMatters: String,
        suggestedAction: ActionType,
        sourceName: String,
        url: URL,
        publishedAt: Date?,
        score: Int,
        isRead: Bool = false,
        isSaved: Bool = false,
        isMuted: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.articleID = articleID
        self.title = title
        self.summary = summary
        self.category = category
        self.importance = importance
        self.whyItMatters = whyItMatters
        self.suggestedAction = suggestedAction
        self.sourceName = sourceName
        self.url = url
        self.publishedAt = publishedAt
        self.score = score
        self.isRead = isRead
        self.isSaved = isSaved
        self.isMuted = isMuted
        self.createdAt = createdAt
    }
}

public struct RefreshReport: Sendable {
    public var startedAt: Date
    public var completedAt: Date
    public var sourceCount: Int
    public var successfulSourceCount: Int
    public var fetchedArticleCount: Int
    public var candidateCount: Int
    public var briefingItems: [BriefingItem]
    public var failures: [String]

    public init(
        startedAt: Date,
        completedAt: Date,
        sourceCount: Int,
        successfulSourceCount: Int,
        fetchedArticleCount: Int,
        candidateCount: Int,
        briefingItems: [BriefingItem],
        failures: [String]
    ) {
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.sourceCount = sourceCount
        self.successfulSourceCount = successfulSourceCount
        self.fetchedArticleCount = fetchedArticleCount
        self.candidateCount = candidateCount
        self.briefingItems = briefingItems
        self.failures = failures
    }
}
