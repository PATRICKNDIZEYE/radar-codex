import Foundation
import RadarCore
import Testing

struct FeedParserTests {
    @Test
    func parsesRSSItemsAndCanonicalizesURLs() throws {
        let data = try fixture(named: "rss")
        let source = Source(
            name: "Test RSS",
            feedURL: URL(string: "https://example.com/rss")!,
            category: .aiModels,
            trustScore: 10
        )

        let articles = try FeedParser().parse(data, source: source)

        #expect(articles.count == 2)
        #expect(articles[0].title == "New GPT coding model released")
        #expect(articles[0].canonicalURL == "https://example.com/model")
        #expect(articles[0].rawSummary == "The API adds a larger context window for coding agents.")
        #expect(articles[0].publishedAt != nil)
    }

    @Test
    func parsesAtomEntryLinkAndUpdatedDate() throws {
        let data = try fixture(named: "atom")
        let source = Source(
            name: "Test Atom",
            feedURL: URL(string: "https://example.com/atom")!,
            category: .africaTech,
            sourceType: .atom,
            trustScore: 8
        )

        let articles = try FeedParser().parse(data, source: source)

        #expect(articles.count == 1)
        #expect(articles[0].url.absoluteString == "https://example.com/africa-startup")
        #expect(articles[0].publishedAt != nil)
    }

    private func fixture(named name: String) throws -> Data {
        let url = try #require(
            Bundle.module.url(
                forResource: name,
                withExtension: "xml",
                subdirectory: "Fixtures"
            )
        )
        return try Data(contentsOf: url)
    }
}

