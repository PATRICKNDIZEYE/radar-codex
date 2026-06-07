import Foundation
import GRDB

public actor RadarRepository {
    private let database: DatabaseQueue

    public init(databaseURL: URL) throws {
        try FileManager.default.createDirectory(
            at: databaseURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        database = try DatabaseQueue(path: databaseURL.path)
        try Self.migrator.migrate(database)
    }

    public static func applicationSupportURL() throws -> URL {
        let baseURL = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return baseURL
            .appending(path: "Radar", directoryHint: .isDirectory)
            .appending(path: "Radar.sqlite")
    }

    public func upsertSources(_ sources: [Source]) throws {
        try database.write { db in
            for source in sources {
                try db.execute(
                    sql: """
                    INSERT INTO sources (
                        id, name, feed_url, site_url, category, source_type,
                        is_enabled, trust_score
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    ON CONFLICT(feed_url) DO UPDATE SET
                        name = excluded.name,
                        site_url = excluded.site_url,
                        category = excluded.category,
                        source_type = excluded.source_type,
                        trust_score = excluded.trust_score
                    """,
                    arguments: [
                        source.id.uuidString,
                        source.name,
                        source.feedURL.absoluteString,
                        source.siteURL?.absoluteString,
                        source.category.rawValue,
                        source.sourceType.rawValue,
                        source.isEnabled,
                        source.trustScore
                    ]
                )
            }
        }
    }

    public func saveArticles(_ articles: [Article]) throws -> [Article] {
        try database.write { db in
            var persisted: [Article] = []

            for article in articles {
                if let row = try Row.fetchOne(
                    db,
                    sql: """
                    SELECT * FROM articles
                    WHERE canonical_url = ? OR content_hash = ?
                    LIMIT 1
                    """,
                    arguments: [article.canonicalURL, article.contentHash]
                ) {
                    persisted.append(try Self.article(from: row))
                    continue
                }

                try db.execute(
                    sql: """
                    INSERT INTO articles (
                        id, title, url, canonical_url, source_id, source_name,
                        published_at, fetched_at, raw_summary, category, content_hash
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    arguments: [
                        article.id.uuidString,
                        article.title,
                        article.url.absoluteString,
                        article.canonicalURL,
                        article.sourceID.uuidString,
                        article.sourceName,
                        article.publishedAt,
                        article.fetchedAt,
                        article.rawSummary,
                        article.category.rawValue,
                        article.contentHash
                    ]
                )
                persisted.append(article)
            }

            return persisted
        }
    }

    public func beginFetchRun(sourceCount: Int, startedAt: Date) throws -> UUID {
        let id = UUID()
        try database.write { db in
            try db.execute(
                sql: """
                INSERT INTO fetch_runs (id, started_at, source_count)
                VALUES (?, ?, ?)
                """,
                arguments: [id.uuidString, startedAt, sourceCount]
            )
        }
        return id
    }

    public func completeFetchRun(
        id: UUID,
        completedAt: Date,
        successfulSourceCount: Int,
        fetchedArticleCount: Int,
        failureCount: Int
    ) throws {
        try database.write { db in
            try db.execute(
                sql: """
                UPDATE fetch_runs SET
                    completed_at = ?,
                    successful_source_count = ?,
                    fetched_article_count = ?,
                    failure_count = ?
                WHERE id = ?
                """,
                arguments: [
                    completedAt,
                    successfulSourceCount,
                    fetchedArticleCount,
                    failureCount,
                    id.uuidString
                ]
            )
        }
    }

    public func saveBriefing(_ items: [BriefingItem], runID: UUID) throws {
        try database.write { db in
            for item in items {
                try db.execute(
                    sql: """
                    INSERT INTO briefing_items (
                        id, run_id, article_id, title, summary, category,
                        importance, why_it_matters, suggested_action, source_name,
                        url, published_at, score, is_read, is_saved, is_muted,
                        created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    arguments: [
                        item.id.uuidString,
                        runID.uuidString,
                        item.articleID.uuidString,
                        item.title,
                        item.summary,
                        item.category.rawValue,
                        item.importance.rawValue,
                        item.whyItMatters,
                        item.suggestedAction.rawValue,
                        item.sourceName,
                        item.url.absoluteString,
                        item.publishedAt,
                        item.score,
                        item.isRead,
                        item.isSaved,
                        item.isMuted,
                        item.createdAt
                    ]
                )
            }
        }
    }

    public func latestBriefing(limit: Int = 10) throws -> [BriefingItem] {
        try database.read { db in
            guard let runID = try String.fetchOne(
                db,
                sql: """
                SELECT id FROM fetch_runs
                WHERE completed_at IS NOT NULL
                ORDER BY completed_at DESC
                LIMIT 1
                """
            ) else {
                return []
            }

            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM briefing_items
                WHERE run_id = ? AND is_muted = 0
                ORDER BY score DESC, created_at DESC
                LIMIT ?
                """,
                arguments: [runID, limit]
            )
            return try rows.map(Self.briefingItem(from:))
        }
    }

    public func setSaved(_ isSaved: Bool, briefingItemID: UUID) throws {
        try database.write { db in
            try db.execute(
                sql: "UPDATE briefing_items SET is_saved = ? WHERE id = ?",
                arguments: [isSaved, briefingItemID.uuidString]
            )
        }
    }

    public func setRead(_ isRead: Bool, briefingItemID: UUID) throws {
        try database.write { db in
            try db.execute(
                sql: "UPDATE briefing_items SET is_read = ? WHERE id = ?",
                arguments: [isRead, briefingItemID.uuidString]
            )
        }
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1") { db in
            try db.create(table: "sources") { table in
                table.column("id", .text).primaryKey()
                table.column("name", .text).notNull()
                table.column("feed_url", .text).notNull().unique()
                table.column("site_url", .text)
                table.column("category", .text).notNull()
                table.column("source_type", .text).notNull()
                table.column("is_enabled", .boolean).notNull().defaults(to: true)
                table.column("trust_score", .integer).notNull()
            }

            try db.create(table: "articles") { table in
                table.column("id", .text).primaryKey()
                table.column("title", .text).notNull()
                table.column("url", .text).notNull()
                table.column("canonical_url", .text).notNull().unique()
                table.column("source_id", .text).notNull()
                table.column("source_name", .text).notNull()
                table.column("published_at", .datetime)
                table.column("fetched_at", .datetime).notNull()
                table.column("raw_summary", .text)
                table.column("category", .text).notNull()
                table.column("content_hash", .text).notNull()
            }
            try db.create(
                index: "articles_on_content_hash",
                on: "articles",
                columns: ["content_hash"]
            )

            try db.create(table: "fetch_runs") { table in
                table.column("id", .text).primaryKey()
                table.column("started_at", .datetime).notNull()
                table.column("completed_at", .datetime)
                table.column("source_count", .integer).notNull()
                table.column("successful_source_count", .integer).notNull().defaults(to: 0)
                table.column("fetched_article_count", .integer).notNull().defaults(to: 0)
                table.column("failure_count", .integer).notNull().defaults(to: 0)
            }

            try db.create(table: "briefing_items") { table in
                table.column("id", .text).primaryKey()
                table.column("run_id", .text).notNull()
                    .references("fetch_runs", onDelete: .cascade)
                table.column("article_id", .text).notNull()
                    .references("articles", onDelete: .cascade)
                table.column("title", .text).notNull()
                table.column("summary", .text).notNull()
                table.column("category", .text).notNull()
                table.column("importance", .text).notNull()
                table.column("why_it_matters", .text).notNull()
                table.column("suggested_action", .text).notNull()
                table.column("source_name", .text).notNull()
                table.column("url", .text).notNull()
                table.column("published_at", .datetime)
                table.column("score", .integer).notNull()
                table.column("is_read", .boolean).notNull().defaults(to: false)
                table.column("is_saved", .boolean).notNull().defaults(to: false)
                table.column("is_muted", .boolean).notNull().defaults(to: false)
                table.column("created_at", .datetime).notNull()
            }
            try db.create(
                index: "briefing_items_on_run_id",
                on: "briefing_items",
                columns: ["run_id"]
            )

            try db.create(table: "muted_rules") { table in
                table.autoIncrementedPrimaryKey("id")
                table.column("kind", .text).notNull()
                table.column("value", .text).notNull()
                table.column("created_at", .datetime).notNull()
                table.uniqueKey(["kind", "value"])
            }
        }

        return migrator
    }

    private static func article(from row: Row) throws -> Article {
        guard
            let id = UUID(uuidString: row["id"]),
            let url = URL(string: row["url"]),
            let sourceID = UUID(uuidString: row["source_id"]),
            let category = Category(rawValue: row["category"])
        else {
            throw DatabaseError(message: "Invalid article row")
        }

        var article = Article(
            id: id,
            title: row["title"],
            url: url,
            source: Source(
                id: sourceID,
                name: row["source_name"],
                feedURL: url,
                category: category,
                trustScore: 0
            ),
            publishedAt: row["published_at"],
            fetchedAt: row["fetched_at"],
            rawSummary: row["raw_summary"]
        )
        article.canonicalURL = row["canonical_url"]
        article.contentHash = row["content_hash"]
        return article
    }

    private static func briefingItem(from row: Row) throws -> BriefingItem {
        guard
            let id = UUID(uuidString: row["id"]),
            let articleID = UUID(uuidString: row["article_id"]),
            let category = Category(rawValue: row["category"]),
            let importance = Importance(rawValue: row["importance"]),
            let action = ActionType(rawValue: row["suggested_action"]),
            let url = URL(string: row["url"])
        else {
            throw DatabaseError(message: "Invalid briefing item row")
        }

        return BriefingItem(
            id: id,
            articleID: articleID,
            title: row["title"],
            summary: row["summary"],
            category: category,
            importance: importance,
            whyItMatters: row["why_it_matters"],
            suggestedAction: action,
            sourceName: row["source_name"],
            url: url,
            publishedAt: row["published_at"],
            score: row["score"],
            isRead: row["is_read"],
            isSaved: row["is_saved"],
            isMuted: row["is_muted"],
            createdAt: row["created_at"]
        )
    }
}

