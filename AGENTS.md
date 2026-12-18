# AGENTS.md

Guidance for AI coding agents working in this repository.

## Project overview

ZenCombine is a small, dependency-free library of Combine extensions: a thread-safe `CancellablesBag`,
convenience constructors of `AnyPublisher`, operators (`dropError`, `mapToVoid`, `promoteError`),
merging and combining collections of publishers, and bridges between publishers and `AsyncStream`.

- Distribution: **Swift Package Manager only** (CocoaPods support was dropped — do not add a podspec).
- Swift tools version: **6.4**, language mode: **Swift 6** (strict concurrency checking is on).
- Platforms: iOS 26+, tvOS 26+, macOS 26+, watchOS 26+.
- Product: a single **static** library `ZenCombine`.
- Imports only `Combine` and `Foundation`, so the code compiles on every supported platform.

## Layout

```
Package.swift
Sources/
  CancellablesBag/      CancellablesBag, AnyCancellable.store(in:)
  Extensions/
    AnyPublisher/       justVoid / just / fail..., wrap / wrapAsync, asyncStream, AsyncStream.publisher
    Swift/              Collection.combineLatest, Sequence.merge
  Publisher/            Publisher operators: dropError, mapToVoid, promoteError
  Publishers/           CombineLatestCollection (custom publisher and its subscription)
Tests/                  XCTest target, one file per area
```

## Build & test

```bash
swift build
swift test
# every platform must compile, not only macOS:
xcodebuild -scheme ZenCombine -destination 'generic/platform=iOS' build
xcodebuild -scheme ZenCombine -destination 'generic/platform=tvOS' build
xcodebuild -scheme ZenCombine -destination 'generic/platform=watchOS' build
```

After code changes, build and run the tests to verify them; the build must stay free of warnings.

## Conventions

### Files and naming
- One feature per file, named `<ExtendedType>+<Feature>.swift`, placed in a folder named after the type.
- Custom publishers go to `Sources/Publishers/`.

### Code style
- Indent with **tabs**.
- Blank lines keep the Xcode indentation: inside `{ ... }` a blank line consists of as many tabs as there are
  enclosing braces (one inside a type or an extension, two inside its method). Blank lines at the top level stay empty.
  Never strip this whitespace.
- Annotate the type of a local constant or variable when the compiler has to infer it from a non-trivial
  expression: arithmetic, `??`, ternary operators, collection literals, chains of closures.
  Do not annotate when the type is obvious: initializer calls, properties and methods with a known result type,
  casts and optional bindings of them.
- Avoid `static` stored properties and helper methods: keep constants and logic in instance properties and methods,
  or in a separate helper type whose instance does the work. Static convenience constructors of publishers
  (`AnyPublisher.justVoid`, `.just(_:)`, `.fail(_:)`) are fine.
- Public extensions are declared as `public extension Type { ... }` with a blank line
  after the opening brace and before the closing brace.
- Long calls are split one argument per line (see existing files).
- Group declarations with `// MARK: - <Section>` comments.

### Public API
- The library is consumed by other projects: **do not rename, remove or change signatures/behaviour
  of public declarations** unless explicitly requested. Additive changes are fine; to fix a name,
  add the new declaration and deprecate the old one with `@available(*, deprecated, renamed:)`.
- Value types conform to `Sendable` and `Equatable` whenever possible, generic ones conditionally.

### Concurrency and Combine
- Custom publishers must follow the Combine contract: send `receive(subscription:)` before any value,
  never send values after a completion, send at most one completion, honor the demand,
  and release upstream subscriptions on cancellation and completion.
- Shared mutable state is protected by a lock (`NSRecursiveLock` / `Mutex`); `@unchecked Sendable`
  is allowed only with a comment explaining which lock protects the state.
- Values that cross into another isolation domain (`AsyncStream`, tasks) must be `Sendable`.

### Documentation
Every declaration has a `///` doc comment (no `/** */` blocks) in the following order:

````swift
/// One-sentence summary of what the declaration returns or does.
///
/// Optional discussion: threading, completion and failure behaviour, edge cases.
///
/// ```swift
/// [namePublisher, surnamePublisher].combineLatest
/// 	.map { $0.joined(separator: " ") }
/// ```
///
/// - Parameter publishers: The publishers to combine.
/// - Returns: Description of the result.
````

- Use `- Parameter name:` for a single parameter and `- Parameters:` with an indented list for several.
- Use `- Returns:`, `- Throws:`, `- Warning:` (crashes, deadlocks).
- Code examples use fenced ```` ```swift ```` blocks; the results in examples must be correct (cover them with tests).
- Refer to code with backticks (`nil`, `true`, `AnyPublisher`), write "a Boolean value" for `Bool` results.
- Members that implement protocol requirements inherit their documentation.

## Repository rules
- Do not commit, push, tag or create branches unless the maintainer explicitly asks; leave changes in the working tree for review.
- Releases: commits go to `develop`, `master` is fast-forwarded to `develop`, the release is a lightweight
  tag in the `MAJOR.MINOR.PATCH` format (e.g. `2.0.0`) pushed together with both branches.
- `LICENSE` intentionally has no year in the copyright line.
