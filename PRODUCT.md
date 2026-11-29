# Product

<!-- impeccable:product-schema 1 -->

## Platform

macOS

## Stack

Delegated by the brief: Swift 6, SwiftUI, macOS 14+, Swift Package Manager for a dependency-free, Xcode-openable native project. Universal distribution targets Apple Silicon and Intel.

## Users

Inferred from the explicit brief: Mac users with two or more internet connections (Wi-Fi, Ethernet, iPhone USB, or TetherKit-backed Android USB) who want to operate Net-merge without a terminal and see what each link is doing.

## Product Purpose

NetMerge Studio installs, configures, starts, stops, and monitors the unmodified official Net-merge engine. Success means the user can safely aggregate eligible links, understand live throughput and engine health, and recover from installation or update failures.

## Positioning

A native control surface around the official Net-merge binary: it does not fork, patch, or reimplement the engine, and it never invents operational statistics.

## Operating Context

The app is used from a macOS window and menu bar. It discovers local interfaces, reads real OS byte counters, reads the engine's official status file, and invokes only commands documented by the upstream project. Privileged installation is isolated from the UI process.

## Capabilities and Constraints

- SwiftUI-native, macOS 14 or newer, Dark Mode, Apple Silicon and Intel.
- Required services: `EngineManager`, `EngineUpdater`, `EngineController`, `NetworkMonitor`, and `PrivilegedHelper`.
- Official engine release discovery through the GitHub Releases API and mandatory SHA-256 verification using the asset digest published by GitHub.
- Independent GUI and engine lifecycle, atomic installation, backup, and rollback.
- Detect existing Net-merge installations without requiring Homebrew.
- Use the official `run`, `on`, `off`, `quit`, `status`, `list`, `limit`, `install`, `cleanup`, `version`, `-include`, and `-weight` contracts verified against upstream documentation and source.
- Never modify Net-merge source and never substitute fake traffic or engine state.
- Local-only development. Initialize Git; do not commit, push, or create a remote repository.

## Evidence on Hand

- Official upstream repository: <https://github.com/net-merge/net-merge>
- Official developer documentation: `docs/DEVELOPING.md` in the upstream repository.
- The GitHub Releases API exposes a `sha256:` digest for the universal macOS archive.
- No customer claims, benchmarks, proprietary brand assets, or fabricated screenshots are available.

## Product Principles

1. Upstream truth over guessed behavior.
2. Real telemetry or an explicit unavailable state.
3. Least privilege with auditable operations.
4. Recoverable installs and updates.
5. Native macOS conventions before decorative novelty.

## Accessibility & Inclusion

Use semantic SwiftUI controls, keyboard navigation, system color roles, sufficient contrast, reduced-motion behavior, and VoiceOver labels for charts and status indicators.
