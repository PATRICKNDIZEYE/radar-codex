import CryptoKit
import Foundation

public struct Article: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var url: URL
    public var canonicalURL: String
    public var sourceID: UUID
    public var sourceName: String
    public var publishedAt: Date?
    public var fetchedAt: Date
    public var rawSummary: String?
    public var category: Category
    public var contentHash: String

    public init(
        id: UUID = UUID(),
        title: String,
        url: URL,
        source: Source,
        publishedAt: Date?,
        fetchedAt: Date = Date(),
        rawSummary: String?
    ) {
        let cleanedTitle = title.radarCollapsedWhitespace
        let cleanedSummary = rawSummary?.radarStrippingHTML.radarCollapsedWhitespace

        self.id = id
        self.title = cleanedTitle
        self.url = url
        self.canonicalURL = URLCanonicalizer.canonicalString(for: url)
        self.sourceID = source.id
        self.sourceName = source.name
        self.publishedAt = publishedAt
        self.fetchedAt = fetchedAt
        self.rawSummary = cleanedSummary?.isEmpty == true ? nil : cleanedSummary
        self.category = source.category
        self.contentHash = Self.hash("\(cleanedTitle.lowercased())|\(cleanedSummary ?? "")")
    }

    private static func hash(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}

public enum URLCanonicalizer {
    private static let trackingQueryItems = Set([
        "fbclid", "gclid", "mc_cid", "mc_eid", "ref", "source",
        "utm_campaign", "utm_content", "utm_medium", "utm_source", "utm_term"
    ])

    public static func canonicalString(for url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }

        components.fragment = nil
        components.scheme = components.scheme?.lowercased()
        components.host = components.host?.lowercased()
        components.queryItems = components.queryItems?
            .filter { !trackingQueryItems.contains($0.name.lowercased()) }
            .sorted { $0.name < $1.name }

        if components.queryItems?.isEmpty == true {
            components.queryItems = nil
        }

        if components.path.count > 1, components.path.hasSuffix("/") {
            components.path.removeLast()
        }

        return components.string ?? url.absoluteString
    }
}

extension String {
    var radarCollapsedWhitespace: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var radarStrippingHTML: String {
        replacingOccurrences(
            of: "<[^>]+>",
            with: " ",
            options: .regularExpression
        )
        .replacingOccurrences(of: "&amp;", with: "&")
        .replacingOccurrences(of: "&quot;", with: "\"")
        .replacingOccurrences(of: "&#39;", with: "'")
        .replacingOccurrences(of: "&lt;", with: "<")
        .replacingOccurrences(of: "&gt;", with: ">")
    }
}

