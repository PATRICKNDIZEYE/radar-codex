import Foundation

public struct Deduplicator: Sendable {
    public init() {}

    public func deduplicate(_ articles: [Article]) -> [Article] {
        var canonicalURLs = Set<String>()
        var contentHashes = Set<String>()
        var result: [Article] = []

        for article in articles.sorted(by: newestFirst) {
            guard
                !canonicalURLs.contains(article.canonicalURL),
                !contentHashes.contains(article.contentHash)
            else { continue }

            canonicalURLs.insert(article.canonicalURL)
            contentHashes.insert(article.contentHash)
            result.append(article)
        }

        return result
    }

    private func newestFirst(_ lhs: Article, _ rhs: Article) -> Bool {
        (lhs.publishedAt ?? lhs.fetchedAt) > (rhs.publishedAt ?? rhs.fetchedAt)
    }
}
