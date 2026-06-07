# Radar Product and Engineering Plan

Date: June 7, 2026

## Product Thesis

Radar is a local-first macOS intelligence brief for technical founders and
developers who want useful signals without a feed.

It collects updates from a small set of trusted sources, ranks them
deterministically, summarizes only the strongest candidates, and presents no
more than ten actionable items.

The product is not "AI news." Its value is:

1. Less time spent checking sources.
2. High precision: important items appear, noise does not.
3. Every item explains why it matters and what to do.
4. The experience has a natural stopping point.

`Radar` is a working name. Run a trademark, App Store, and domain-name check
before public launch.

## Investment Rule

Invest time first, not infrastructure.

Until the product passes the 30-day dogfood gate:

- No cloud backend.
- No paid data providers.
- No iPhone app.
- No accounts or sync.
- No team features.
- No crawler.
- No payment integration.
- No custom model training.

Cash spending should be limited to essentials such as signing/distribution and
a domain after the product proves useful.

## Target User

Start with one narrow user:

> A technical founder using a Mac who follows AI, developer tooling,
> cybersecurity, markets, and African technology opportunities.

The first user is the founder. Do not broaden the persona until Radar is used
consistently for at least 30 days.

## Core User Loop

1. Radar refreshes in the background while its login item is running.
2. The user opens the menu-bar panel two or three times per day.
3. Radar presents up to ten ranked items.
4. Each card contains:
   - importance
   - concise title
   - why it matters
   - suggested action
   - source and time
5. The user opens, saves, or mutes an item.
6. Feedback changes later rankings.
7. The session ends. There is no infinite feed.

## MVP

The MVP must:

- Run as a native macOS menu-bar application.
- Fetch at least five reliable RSS or Atom feeds.
- Normalize and deduplicate articles.
- Apply deterministic relevance scoring before any model call.
- Summarize only candidates above the score threshold.
- Use a local Ollama model through a provider abstraction.
- Fall back to non-AI excerpts if Ollama is unavailable.
- Persist sources, articles, briefing items, preferences, and fetch runs.
- Show at most ten briefing cards.
- Support manual refresh, topic/source muting, and category filters.
- Launch at login when enabled.
- Clearly show fetch and model failures.

The MVP does not need:

- Full article extraction.
- Website crawling.
- WidgetKit.
- Push notifications.
- Cloud AI.
- User accounts.
- Sync.
- Payments.
- Personalization learned by a model.

## Recommended Stack

### Application

- Language: Swift 6
- UI: SwiftUI
- macOS integration: AppKit only where needed for `NSPanel` behavior
- Menu-bar entry: `MenuBarExtra`
- Minimum target: macOS 14
- Concurrency: Swift structured concurrency, actors, and `async/await`
- Dependency management: Swift Package Manager

Use `MenuBarExtra` with a window-style presentation first. Add a custom
`NSPanel` only if testing proves the standard presentation cannot deliver the
required focus and keyboard behavior.

### Storage

- Database: system SQLite
- Swift layer: GRDB 7.x
- Connection: `DatabaseQueue` initially
- Schema management: GRDB `DatabaseMigrator`
- Search: SQLite FTS5 only when saved-item search is added

GRDB is preferable to handwritten SQLite wrappers because it provides explicit
migrations, typed records, observation, and predictable concurrency. It is also
preferable to SwiftData here because Radar needs transparent SQL, strong unique
constraints, deterministic migrations, and easy inspection during debugging.

### Networking and Feeds

- HTTP: Foundation `URLSession`
- Feed parsing: Foundation `XMLParser`
- Date parsing: a small tested set of RSS/Atom date formatters
- Retry: bounded exponential backoff with per-host limits
- Caching: `ETag` and `Last-Modified` headers
- Reachability: attempt requests and report failures; do not build logic around
  reachability status

Do not add a feed-parser dependency until real feeds demonstrate that the
built-in parser is insufficient.

### Local AI

- Runtime: Ollama
- API: `POST /api/chat`
- Output: JSON Schema passed through Ollama's structured-output `format` field
- Model: user-configurable; never hardcode product behavior to one model name
- Generation settings: low temperature and a strict token limit
- Validation: decode into a Swift `Codable` response, reject invalid enum values,
  and fall back safely

Define this boundary:

```swift
protocol SummarizationProvider: Sendable {
    func summarize(_ input: SummaryInput) async throws -> SummaryResult
}
```

Implement:

- `OllamaSummarizationProvider`
- `ExcerptSummarizationProvider`
- `MockSummarizationProvider` for tests and previews

The model does not choose which articles enter the candidate set. Deterministic
scoring does that first, keeping latency and hallucination risk bounded.

### Scheduling and Startup

- In-process scheduling: an actor using `ContinuousClock`
- Startup: `SMAppService` login item
- Refresh interval: two hours by default
- Manual refresh: minimum five-minute cooldown
- Overlap protection: one fetch run at a time

An in-process timer does not run after the app is quit. The MVP should state
this honestly. A dedicated launch agent is a later option only if users need
refreshes while the UI app is not running.

### Quality and Operations

- Unit tests: Swift Testing
- UI tests: XCTest UI tests for the top briefing flow
- Feed fixtures: checked-in RSS and Atom samples
- Network tests: custom `URLProtocol` stubs
- Logging: `OSLog` with fetch-run IDs and no article body logging
- CI: GitHub Actions on a macOS runner
- Code signing: Developer ID and notarization for external beta
- Updates: manual beta releases first; evaluate Sparkle after product validation

## Architecture

```text
MenuBar UI
    |
AppState / BriefingStore (@MainActor)
    |
RefreshCoordinator actor
    |
    +-- FeedClient -> FeedParser -> ArticleNormalizer
    +-- Deduplicator
    +-- RelevanceScorer
    +-- SummarizationProvider
    +-- BriefingRanker
    |
RadarRepository
    |
GRDB / SQLite
```

Rules:

- Views do not perform networking or SQL.
- The refresh coordinator owns the pipeline.
- Database records are separate from UI view models where behavior diverges.
- Raw model output is never rendered without schema validation.
- A failed source does not fail the full refresh.
- A failed summary does not discard the article.

## Initial Data Model

Use these tables:

- `sources`
- `articles`
- `article_sources`
- `briefing_items`
- `muted_rules`
- `preferences`
- `fetch_runs`
- `source_fetch_results`

Important constraints:

- Canonical article URL must be unique when available.
- Content hash must be indexed.
- A briefing item must reference an article.
- Source URL must be unique.
- Store timestamps in UTC.
- Store ranking components, not only the final score, so ranking decisions can
  be debugged.

Add `article_sources` because one story may appear in multiple feeds. This makes
cross-source confirmation explicit instead of duplicating articles.

## Ranking V1

Ranking must be explainable. Record each component:

```text
finalScore =
  sourceTrust
  + topicMatch
  + eventMatch
  + freshness
  + crossSourceConfirmation
  + userPreference
  - noisePenalty
```

Start with the supplied scoring rules, then tune them from observed errors.

Hard filters:

- Disabled or muted source.
- Muted keyword or topic.
- Duplicate canonical URL or content hash.
- Older than the configured horizon, initially 72 hours.
- Empty title and empty description.

Only send the top 15 scored candidates to the summarizer. After summarization,
rank again and display at most 10.

The first useful feedback signals are:

- opened
- saved
- muted source
- muted topic
- dismissed

Do not train a model from these. Adjust transparent preference weights.

## Four-Week Build Plan

### Week 1: Prove the Pipeline

- Create the Swift package/core module and macOS app shell.
- Implement five feed fixtures and five live sources.
- Normalize URLs and dates.
- Store sources, articles, and fetch runs in GRDB.
- Implement duplicate detection and deterministic scoring.
- Build a developer-only screen that shows score components.

Exit condition:

- Five feeds refresh without crashing.
- Re-running a refresh creates no duplicate articles.
- Every candidate has an explainable score.

### Week 2: Produce a Reliable Brief

- Add the Ollama provider with schema-constrained output.
- Add the excerpt fallback.
- Build briefing generation and top-ten limits.
- Build menu-bar UI and briefing cards.
- Add open, save, dismiss, and mute actions.
- Add loading, empty, offline, partial-failure, and Ollama-missing states.

Exit condition:

- One click produces a usable brief from live feeds.
- Invalid model output cannot break the UI or database.
- The brief remains useful with Ollama stopped.

### Week 3: Make It Daily-Usable

- Add settings and source management.
- Add the two-hour scheduler and refresh cooldown.
- Add launch-at-login.
- Add category tabs without separate infinite lists.
- Add logging and a fetch diagnostics view.
- Add unit and integration tests around the refresh pipeline.

Exit condition:

- Radar can run for three days without manual repair.
- One failed feed does not block other feeds.
- Settings persist across launches.

### Week 4: Dogfood and Remove Noise

- Use Radar every day.
- Label every bad inclusion and important omission.
- Tune source trust, scoring, and deduplication.
- Remove unreliable sources.
- Measure latency, failure rate, and model usage.
- Improve accessibility and keyboard navigation.
- Sign and notarize a private beta build.

Exit condition:

- At least 70% of displayed items are judged useful.
- No duplicate story appears in one brief.
- A normal brief is consumed in under five minutes.
- Refresh succeeds for at least 95% of enabled sources over seven days.

## Validation Gates

### Gate 1: Technical Spike

Complete in 48 hours:

- Fetch five real feeds.
- Parse and deduplicate them.
- Generate five schema-valid summaries locally.
- Render static briefing cards.

Stop and fix the architecture if this cannot be made reliable.

### Gate 2: Personal Value

After 30 days, continue only if:

- Radar was opened on at least 20 days.
- It surfaced at least five items that changed a decision or action.
- Useful-item precision is at least 70%.
- Checking Radar replaced other source-checking rather than adding another habit.

### Gate 3: External Demand

Invite ten users from the target persona. Continue toward a paid product only
if at least five use it weekly after four weeks and at least three explicitly
agree to pay for the result.

Do not use downloads or compliments as the main success metric. Retention and
changed decisions matter.

## Distribution Without Social Media

- Directly interview technical founders and developers.
- Invite a small private beta by email.
- Publish a simple landing page with a sample daily brief.
- Write searchable technical notes about local-first intelligence filtering.
- Ask beta users for one referral only after they have used Radar for a week.
- Build an email waitlist; do not build an audience feed.

The best acquisition asset is an anonymized sample brief that demonstrates the
quality of the filter.

## Main Risks

### Poor Precision

The product fails if ten items still feel noisy. Solve this through source
quality, deterministic ranking, and ruthless limits before changing models.

### Source Reliability

RSS feeds disappear and formats vary. Track per-source health, preserve feed
fixtures, and let one source fail independently.

### Copyright and Terms

For the product version, store and display titles, short source-provided
excerpts, generated analysis, and links. Do not republish full articles.
Review each commercial source's terms before crawling or selling source packs.

### Local Model Friction

Many users will not have Ollama installed or enough memory for a large model.
The non-AI fallback is mandatory. Cloud summarization is a later opt-in feature.

### Background Expectations

macOS may suspend or terminate processes, and an app cannot refresh after it is
quit. Communicate actual last-refresh status and avoid promising exact timing.

### Scope Expansion

The crawler, mobile app, cloud service, and source marketplace are separate
products. None should enter the MVP backlog.

## Immediate Build Order

1. Create the Xcode macOS project and `RadarCore` Swift package.
2. Add GRDB and the first migration.
3. Build feed fixtures and parser tests.
4. Implement the end-to-end refresh pipeline using a mock summarizer.
5. Add Ollama structured output.
6. Connect the pipeline to the menu-bar UI.
7. Dogfood before adding more sources.

## Definition of Done for Version 0.1

Radar 0.1 is done when a clean Mac build can:

- launch from Xcode and appear in the menu bar
- fetch at least five configured feeds
- tolerate individual feed failures
- deduplicate and score articles
- create validated local summaries when Ollama is available
- create fallback briefings when it is not
- display no more than ten cards
- persist state and mute rules
- refresh on schedule while running
- pass parser, scoring, repository, and refresh-pipeline tests

Anything beyond this definition waits until the 30-day validation gate.
