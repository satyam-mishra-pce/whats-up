# Contributing to WhatsUp

Thanks for helping make WhatsUp the best native AI resource monitor for macOS!

## Quick Setup

WhatsUp has **zero external dependencies** and builds directly with Swift Package Manager on macOS 26 (Tahoe) or later:

```bash
# Run the test suite
swift test

# Build release bundle (dist/WhatsUp.app)
./scripts/build_app.sh

# Optional: build a drag-to-Applications DMG (dist/WhatsUp-1.0.0.dmg)
./scripts/build_app.sh --dmg
```

## Adding a New AI Agent, Harness, or Model Resolver

1. **Agent / Harness Detection:**
   - Add a case to `AgentKind` in `Sources/WhatsUpCore/Models/ProcessModels.swift`.
   - Add strict detection rules (and false-positive guards!) in `Sources/WhatsUpCore/Attribution/AgentClassifier.swift`.
   - Never match bare login shells (`zsh -l`, `bash -l`) or generic search/editor tools (`grep`, `rg`, `vim`).
2. **Model Attribution (Privacy-First):**
   - Add non-secret CLI flags, whitelisted model env vars (`ProcessSampler.allowedModelEnvKeys`), or mtime-cached local config parsing in `Sources/WhatsUpCore/Attribution/ModelResolver.swift`.
   - **Never** read API keys, tokens, credentials, or prompt contents.
3. **Tests:**
   - Add unit tests in `Tests/WhatsUpCoreTests/WhatsUpCoreTests.swift` covering both positive detection and false-positive prevention.

## Design & Code Standards

- Read [AGENTS.md](AGENTS.md) before changing any UI, layout, or styling — WhatsUp follows strict native macOS 26 Liquid Glass, monochrome-first color discipline, and zero-lag scrolling rules.
- Ensure `swift test` passes and `swift build -c release` compiles with **zero Swift 6 strict concurrency or deprecation warnings**.
- Verify UI changes in both **Dark Mode** and **Light Mode** (active and inactive windows).
