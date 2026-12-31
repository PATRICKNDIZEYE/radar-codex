import Foundation

public enum FeedParserError: LocalizedError {
    case malformedFeed(String)

    public var errorDescription: String? {
        switch self {
        case .malformedFeed(let detail):
            "The feed could not be parsed: \(detail)"
        }
    }
}

public struct FeedParser: Sendable {
    public init() {}

    public func parse(_ data: Data, source: Source, fetchedAt: Date = Date()) throws -> [Article] {
        let delegate = FeedXMLDelegate(source: source, fetchedAt: fetchedAt)
        let parser = XMLParser(data: data)
        parser.delegate = delegate

        guard parser.parse() else {
            throw FeedParserError.malformedFeed(
                parser.parserError?.localizedDescription ?? "Unknown XML error"
            )
        }

        return delegate.articles
    }
}

private final class FeedXMLDelegate: NSObject, XMLParserDelegate {
    private struct Entry {
        var title = ""
        var link = ""
        var summary = ""
        var published = ""
        var updated = ""
    }

    let source: Source
    let fetchedAt: Date
    var articles: [Article] = []

    private let dateParser = FeedDateParser()
    private var entry: Entry?
    private var text = ""
    private var currentElement = ""

    init(source: Source, fetchedAt: Date) {
        self.source = source
        self.fetchedAt = fetchedAt
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let name = (qName ?? elementName).lowercased()
        currentElement = name
        text = ""

        if name == "item" || name == "entry" {
            entry = Entry()
        }

        if name == "link", entry != nil, let href = attributeDict["href"], !href.isEmpty {
            let relation = attributeDict["rel"]?.lowercased()
            if relation == nil || relation == "alternate" {
                entry?.link = href
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let name = (qName ?? elementName).lowercased()
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard entry != nil else {
            text = ""
            return
        }

        switch name {
        case "title":
            if entry?.title.isEmpty == true { entry?.title = value }
        case "link":
            if entry?.link.isEmpty == true { entry?.link = value }
        case "description", "summary", "content", "content:encoded":
            if entry?.summary.isEmpty == true { entry?.summary = value }
        case "pubdate", "published", "dc:date":
            if entry?.published.isEmpty == true { entry?.published = value }
        case "updated":
            if entry?.updated.isEmpty == true { entry?.updated = value }
        case "item", "entry":
            finishEntry()
        default:
            break
        }

        text = ""
        currentElement = ""
    }

    private func finishEntry() {
        defer { entry = nil }

        guard
            let entry,
            !entry.title.radarCollapsedWhitespace.isEmpty,
            let url = URL(string: entry.link.trimmingCharacters(in: .whitespacesAndNewlines))
        else {
            return
        }

        articles.append(
            Article(
                title: entry.title,
                url: url,
                source: source,
                publishedAt: dateParser.date(from: entry.published)
                    ?? dateParser.date(from: entry.updated),
                fetchedAt: fetchedAt,
                rawSummary: entry.summary
            )
        )
    }
}

private final class FeedDateParser {
    private let internetDateTime = ISO8601DateFormatter()
    private let internetDateTimeFractional: ISO8601DateFormatter
    private let formatters: [DateFormatter]

    init() {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.internetDateTimeFractional = fractional
        self.formatters = [
            Self.formatter("EEE, dd MMM yyyy HH:mm:ss Z", locale: "en_US_POSIX"),
            Self.formatter("EEE, d MMM yyyy HH:mm:ss Z", locale: "en_US_POSIX"),
            Self.formatter("dd MMM yyyy HH:mm:ss Z", locale: "en_US_POSIX"),
            Self.formatter("yyyy-MM-dd HH:mm:ss Z", locale: "en_US_POSIX")
        ]
    }

    func date(from value: String) -> Date? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }

        return internetDateTimeFractional.date(from: value)
            ?? internetDateTime.date(from: value)
            ?? formatters.lazy.compactMap { $0.date(from: value) }.first
    }

    private static func formatter(_ format: String, locale: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.dateFormat = format
        return formatter
    }
}
