# DevCenter

Native macOS menu bar app: system metrics (CPU, RAM, network, processes, disk, battery,
temperature) and Colima containers. SwiftUI `MenuBarExtra(.window)`, macOS 14+, Swift 6.

## Layout

- `Packages/DevCenterCore` — all logic (samplers, Docker/Colima clients, monitors, formatting).
  Never imports SwiftUI or AppKit. Tests live here.
- `App/` — views, Settings, String Catalog. Composition root is `App/DevCenterApp.swift`.

## Commands

- Tests: `swift test --package-path Packages/DevCenterCore`
- Integration tests (real Colima): `DEVCENTER_INTEGRATION=1 swift test --package-path Packages/DevCenterCore`
- Build: `xcodegen generate && xcodebuild -project DevCenter.xcodeproj -scheme DevCenter -configuration Debug -derivedDataPath build/dd build`

## Branches

- Feature branches open pull requests into `develop` (the default branch).
- `develop` is merged into `main` through a pull request; the `Branch flow` check rejects any other source.
- Releases are tags `vX.Y.Z` on `main`; the release workflow builds and publishes the DMG.
- Direct pushes to `main` and `develop` are blocked.

## Architecture

Apple "MV" with Observation: `SystemMonitor` and `ContainerMonitor` (`@Observable @MainActor`)
are the only state the UI reads. Root views read them from the environment; leaf views take
plain values and closures. `ContainerRuntime` is the only protocol (IO boundary + test fake +
v2 consumer).

## Code conventions

1. All code, names, comments and commit messages in English. User-facing text only in `App/Resources/Localizable.xcstrings` (en, pt-BR).
2. Swift API Design Guidelines. Uniform acronym case (`CPUUsage`, `cpuUsage`, `containerID`). Side-effect functions are verbs; pure queries are nouns; Bools start with `is`/`has`/`can`.
3. Units in the type or name: time is `Duration`; `bytes`, `bytesPerSecond`; every `percent` is a `Double` 0–100, stated in its doc comment.
4. One main type per file, named after it. Extensions in `Type+Concern.swift`.
5. Prefer `struct`/`enum`; classes are `final`. `actor` only for mutable state that must stay off the main actor. `@MainActor` only for observable models and UI.
6. Every `if`/`else`/`guard` uses braces. Early exit with `guard`. Ternary only with one condition, never nested. Three or more branches: `switch` or a local function with early returns.
7. No `!`, `try!`, `fatalError`, `precondition` in runtime code (tests excepted).
8. No `@unchecked Sendable` / `nonisolated(unsafe)` without a `// Safety:` comment.
9. No Combine, `Timer` or `DispatchQueue.main`. Use async/await, `Task`, `MainActor`. GCD only to bridge blocking syscalls or `Process`.
10. No singletons of our own types; init injection; composition root is `DevCenterApp`.
11. A protocol needs a real seam (test fake, OS/IO boundary, or known v2 consumer); the reason goes in its doc comment.
12. Pure math is a `static func` on the value type it produces, with unit tests.
13. Leaf views take plain values; only root views read models from the environment; no business logic in views.
14. `private` by default; Core exposes `public` only what the App uses.
15. Named constants, no magic numbers.
16. `os.Logger` (subsystem `local.devcenter`, one category per area). No `print` outside tests.
17. Comments explain why, not what. Public API has doc comments.
18. No third-party dependencies.
19. Private API only in `ThermalSampler.swift`.
