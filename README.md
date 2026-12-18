# ZenCombine

[![Swift 6.4](https://img.shields.io/badge/Swift-6.4-orange.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/platforms-iOS%20%7C%20tvOS%20%7C%20macOS%20%7C%20watchOS-lightgrey.svg)](https://swift.org)
[![Swift Package Manager](https://img.shields.io/badge/SPM-compatible-brightgreen.svg)](https://swift.org/package-manager/)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

ZenCombine is a collection of convenient and concise extensions for the Combine framework: a thread-safe bag
of cancellables, shortcuts for common publishers and operators, combining and merging collections of publishers,
and bridges between publishers and Swift Concurrency.

## Requirements

- **iOS** 26.0+ / **tvOS** 26.0+ / **watchOS** 26.0+ / **macOS** 26.0+
- Xcode with Swift 6.4+

## Installation

ZenCombine is distributed via [Swift Package Manager](https://swift.org/package-manager/):

```swift
dependencies: [
	.package(url: "https://github.com/roland19deschain/ZenCombine.git", from: "2.0.0")
]
```

## Usage

### Cancellables bag

`CancellablesBag` is a reference-type, thread-safe alternative to `Set<AnyCancellable>`
that cancels its subscriptions when it is deallocated:

```swift
final class ProfileViewModel {
	private let bag = CancellablesBag()

	func bind(to service: ProfileService) {
		service.namePublisher
			.sink { [weak self] name in self?.name = name }
			.store(in: bag)
	}
}
```

### Publishers and operators

```swift
func save() -> AnyPublisher<Void, Error> {
	.justVoid
}

AnyPublisher<Int, Error>.just(42)
AnyPublisher<Int, URLError>.fail(URLError(.notConnectedToInternet))
AnyPublisher<Data, Never>.wrapAsync(qos: .utility, compress(data)) // computed on a global queue

publisher.dropError // finishes instead of failing
publisher.mapToVoid // replaces values with ()
Just(42).promoteError() // AnyPublisher<Int, SomeError>
```

### Collections of publishers

```swift
[namePublisher, surnamePublisher].combineLatest // [String] every time one of them emits
	.map { $0.joined(separator: " ") }

[firstPublisher, secondPublisher].merge // values of both, as they arrive
```

`combineLatest` subscribes to the publishers on the first request, honors the demand of the subscriber
(keeping only the latest combination), fails as soon as one publisher fails and finishes when all of them finish;
an empty collection finishes immediately.

### Swift Concurrency

```swift
for await value in publisher.asyncStream {
	print(value)
}

stream.publisher
	.sink { print($0) }
```

`asyncStream` and `AsyncStream.publisher` require `Sendable` elements. The stream behind `publisher` is iterated
when the first subscriber requests values and stops when all subscribers cancel. `AsyncStream` supports a single
consumer, so subscribe to the publisher of a stream from one `publisher` access only.

Every public declaration is documented: use Quick Help in Xcode (⌥-click) for details and examples.

## License

ZenCombine is released under an MIT license. See [LICENSE](LICENSE) for more information.
