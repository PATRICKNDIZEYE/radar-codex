import Foundation

public struct Source: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var feedURL: URL
    public var siteURL: URL?
    public var category: Category
    public var sourceType: SourceType
    public var isEnabled: Bool
    public var trustScore: Int

    public init(
        id: UUID = UUID(),
        name: String,
        feedURL: URL,
        siteURL: URL? = nil,
        category: Category,
        sourceType: SourceType = .rss,
        isEnabled: Bool = true,
        trustScore: Int
    ) {
        self.id = id
        self.name = name
        self.feedURL = feedURL
        self.siteURL = siteURL
        self.category = category
        self.sourceType = sourceType
        self.isEnabled = isEnabled
        self.trustScore = min(max(trustScore, 0), 10)
    }
}

public enum DefaultSources {
    public static let all: [Source] = [
        Source(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!,
            name: "GitHub Changelog",
            feedURL: URL(string: "https://github.blog/changelog/feed/")!,
            siteURL: URL(string: "https://github.blog/changelog/"),
            category: .devTools,
            trustScore: 10
        ),
        Source(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000002")!,
            name: "Cloudflare Blog",
            feedURL: URL(string: "https://blog.cloudflare.com/rss/")!,
            siteURL: URL(string: "https://blog.cloudflare.com/"),
            category: .cybersecurity,
            trustScore: 9
        ),
        Source(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000003")!,
            name: "CISA Advisories",
            feedURL: URL(string: "https://www.cisa.gov/cybersecurity-advisories/all.xml")!,
            siteURL: URL(string: "https://www.cisa.gov/news-events/cybersecurity-advisories"),
            category: .cybersecurity,
            trustScore: 10
        ),
        Source(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000004")!,
            name: "Hugging Face",
            feedURL: URL(string: "https://huggingface.co/blog/feed.xml")!,
            siteURL: URL(string: "https://huggingface.co/blog"),
            category: .aiModels,
            trustScore: 9
        ),
        Source(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000005")!,
            name: "TechCabal",
            feedURL: URL(string: "https://techcabal.com/feed/")!,
            siteURL: URL(string: "https://techcabal.com/"),
            category: .africaTech,
            trustScore: 8
        )
    ]
}
