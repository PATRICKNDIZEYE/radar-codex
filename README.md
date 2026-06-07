# Radar

Radar is a local-first macOS intelligence brief. It fetches trusted RSS and
Atom sources, filters recent high-signal updates, and displays no more than ten
actionable items from the menu bar.

## Current Status

The v0.1 foundation includes:

- SwiftUI `MenuBarExtra` application
- five live RSS sources
- RSS and Atom parsing
- URL canonicalization and deduplication
- deterministic relevance scoring
- 72-hour article horizon
- source and category diversity limits
- Ollama structured-output integration
- excerpt-based fallback when Ollama is unavailable
- GRDB/SQLite persistence
- two-hour in-process scheduler
- manual refresh cooldown
- save/read actions
- launch-at-login setting

## Requirements

- macOS 14 or newer
- Xcode 16 or newer
- Optional: Ollama and a local model

## Run

Open `Radar.xcodeproj` in Xcode and run the `Radar` scheme.

For a quick pipeline-only development launch, use:

```bash
swift run RadarApp
```

The app appears as a bolt icon in the macOS menu bar.

## Test

```bash
swift test
```

## Local AI

Radar defaults to:

```text
Endpoint: http://localhost:11434
Model: gemma3:4b
```

Without Ollama, Radar still works using concise source excerpts and
deterministic action labels.

To enable local AI after installing a model:

```bash
ollama serve
ollama pull gemma3:4b
```

The model download requires additional disk space and bandwidth.

## Data

The local database is stored at:

```text
~/Library/Application Support/Radar/Radar.sqlite
```

No account or cloud backend is used.
