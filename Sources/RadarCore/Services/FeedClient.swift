import Foundation

public enum FeedClientError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "The source returned an invalid response."
        case .httpStatus(let status):
            "The source returned HTTP \(status)."
        }
    }
}

public struct FeedClient: Sendable {
    private let session: URLSession
    private let parser: FeedParser

    public init(session: URLSession = .shared, parser: FeedParser = FeedParser()) {
        self.session = session
        self.parser = parser
    }

    public func fetch(_ source: Source, fetchedAt: Date = Date()) async throws -> [Article] {
        var request = URLRequest(url: source.feedURL)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadRevalidatingCacheData
        request.setValue("Radar/0.1 (+local macOS intelligence brief)", forHTTPHeaderField: "User-Agent")
        request.setValue(
            "application/rss+xml, application/atom+xml, application/xml, text/xml",
            forHTTPHeaderField: "Accept"
        )

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw FeedClientError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw FeedClientError.httpStatus(response.statusCode)
        }

        return try parser.parse(data, source: source, fetchedAt: fetchedAt)
    }
}

