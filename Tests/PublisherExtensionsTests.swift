import XCTest
import Combine
@testable import ZenCombine

final class PublisherExtensionsTests: XCTestCase {
	
	// MARK: - Nested Types
	
	private struct TestError: Error, Equatable {}
	
	// MARK: - AnyPublisher+Convenience
	
	func testJustPublishers() {
		XCTAssertEqual(values(of: AnyPublisher<Void, Never>.justVoid).count, 1)
		XCTAssertEqual(values(of: AnyPublisher<Bool, Never>.justTrue), [true])
		XCTAssertEqual(values(of: AnyPublisher<Bool, Never>.justFalse), [false])
		XCTAssertEqual(values(of: AnyPublisher<Int, Never>.just(42)), [42])
		XCTAssertEqual(values(of: AnyPublisher<Int?, Never>.justNil), [nil])
	}
	
	func testFail() {
		var completion: Subscribers.Completion<TestError>?
		let cancellable = AnyPublisher<Int, TestError>.fail(TestError()).sink(
			receiveCompletion: { completion = $0 },
			receiveValue: { _ in XCTFail("No values expected") }
		)
		XCTAssertEqual(completion, .failure(TestError()))
		cancellable.cancel()
	}
	
	// MARK: - AnyPublisher+Wrap
	
	func testWrap() {
		XCTAssertEqual(values(of: AnyPublisher<Int, Never>.wrap(7)), [7])
	}
	
	func testWrapAsyncComputesOnGlobalQueue() {
		let expectation = expectation(description: "value")
		let cancellable = AnyPublisher<Bool, Never>.wrapAsync(qos: .utility, Thread.isMainThread).sink { isMainThread in
			XCTAssertFalse(isMainThread)
			expectation.fulfill()
		}
		wait(for: [expectation], timeout: 5)
		cancellable.cancel()
	}
	
	// MARK: - Publisher+Convenience
	
	func testDropError() {
		let subject = PassthroughSubject<Int, TestError>()
		var received: [Int] = []
		var finished = false
		let cancellable = subject.dropError.sink(
			receiveCompletion: { _ in finished = true },
			receiveValue: { received.append($0) }
		)
		subject.send(1)
		subject.send(completion: .failure(TestError()))
		XCTAssertEqual(received, [1])
		XCTAssertTrue(finished)
		cancellable.cancel()
	}
	
	func testMapToVoidAndPromoteError() {
		XCTAssertEqual(values(of: Just(5).mapToVoid).count, 1)
		let promoted: AnyPublisher<Int, TestError> = Just(5).promoteError()
		XCTAssertEqual(values(of: promoted.replaceError(with: 0)), [5])
	}
	
	// MARK: - Sequence+Publisher
	
	func testMerge() {
		let first = PassthroughSubject<Int, Never>()
		let second = PassthroughSubject<Int, Never>()
		var received: [Int] = []
		var finished = false
		let cancellable = [first, second].merge.sink(
			receiveCompletion: { _ in finished = true },
			receiveValue: { received.append($0) }
		)
		first.send(1)
		second.send(2)
		first.send(completion: .finished)
		XCTAssertFalse(finished)
		second.send(completion: .finished)
		XCTAssertEqual(received, [1, 2])
		XCTAssertTrue(finished)
		cancellable.cancel()
	}
	
	// MARK: - Collection+CombineLatest
	
	func testCombineLatest() {
		let first = PassthroughSubject<Int, Never>()
		let second = PassthroughSubject<Int, Never>()
		var received: [[Int]] = []
		var finished = false
		let cancellable = [first, second].combineLatest.sink(
			receiveCompletion: { _ in finished = true },
			receiveValue: { received.append($0) }
		)
		first.send(1)
		XCTAssertTrue(received.isEmpty)
		second.send(2)
		first.send(3)
		first.send(completion: .finished)
		XCTAssertFalse(finished)
		second.send(completion: .finished)
		XCTAssertEqual(received, [[1, 2], [3, 2]])
		XCTAssertTrue(finished)
		cancellable.cancel()
	}
	
	func testCombineLatestFails() {
		let first = PassthroughSubject<Int, TestError>()
		let second = PassthroughSubject<Int, TestError>()
		var completion: Subscribers.Completion<TestError>?
		let cancellable = [first, second].combineLatest.sink(
			receiveCompletion: { completion = $0 },
			receiveValue: { _ in }
		)
		first.send(completion: .failure(TestError()))
		XCTAssertEqual(completion, .failure(TestError()))
		cancellable.cancel()
	}
	
	// MARK: - AnyPublisher+AsyncStream
	
	func testAsyncStream() async {
		let publisher = [1, 2, 3].publisher.eraseToAnyPublisher()
		var received: [Int] = []
		for await value in publisher.asyncStream {
			received.append(value)
		}
		XCTAssertEqual(received, [1, 2, 3])
	}
	
	// MARK: - AsyncStream+Publisher
	
	func testStreamPublisherDeliversElementsYieldedBeforeSubscription() async throws {
		// The stream used to be iterated as soon as the property was accessed,
		// so the elements sent before the subscription were lost.
		let stream = AsyncStream<Int> { continuation in
			continuation.yield(1)
			continuation.yield(2)
			continuation.finish()
		}
		let publisher = stream.publisher
		try await Task.sleep(for: .milliseconds(100))
		var received: [Int] = []
		for await value in publisher.values {
			received.append(value)
		}
		XCTAssertEqual(received, [1, 2])
	}
	
	func testCancellingStreamPublisherTerminatesStream() async {
		// The task that iterated the stream used to run forever.
		let terminated = expectation(description: "terminated")
		let received = expectation(description: "received")
		let stream = AsyncStream<Int> { continuation in
			continuation.onTermination = { _ in
				terminated.fulfill()
			}
			continuation.yield(1)
		}
		let cancellable = stream.publisher.sink { _ in
			received.fulfill()
		}
		await fulfillment(of: [received], timeout: 5)
		cancellable.cancel()
		await fulfillment(of: [terminated], timeout: 5)
	}
	
	func testStreamPublisherAccessedTwice() async {
		// Every access used to start its own iteration of the same stream, which traps.
		let stream = AsyncStream<Int> { continuation in
			continuation.yield(1)
			continuation.finish()
		}
		_ = stream.publisher
		var received: [Int] = []
		for await value in stream.publisher.values {
			received.append(value)
		}
		XCTAssertEqual(received, [1])
	}
	
	func testStreamPublisherSubscribersShareIteration() async {
		let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
		let publisher = stream.publisher
		let firstValues = Collector<Int>()
		let secondValues = Collector<Int>()
		let finished = expectation(description: "finished")
		finished.expectedFulfillmentCount = 2
		let first = publisher.sink(
			receiveCompletion: { _ in finished.fulfill() },
			receiveValue: { firstValues.append($0) }
		)
		let second = publisher.sink(
			receiveCompletion: { _ in finished.fulfill() },
			receiveValue: { secondValues.append($0) }
		)
		continuation.yield(1)
		continuation.yield(2)
		continuation.finish()
		await fulfillment(of: [finished], timeout: 5)
		XCTAssertEqual(firstValues.values, [1, 2])
		XCTAssertEqual(secondValues.values, [1, 2])
		first.cancel()
		second.cancel()
	}
	
	// MARK: - Helpers
	
	/// Returns the values the publisher emits synchronously on subscription.
	private func values<P: Publisher>(of publisher: P) -> [P.Output] where P.Failure == Never {
		var values: [P.Output] = []
		let cancellable = publisher.sink { values.append($0) }
		cancellable.cancel()
		return values
	}
	
}

// MARK: - Collector

/// Collects values received on any thread.
private final class Collector<Value>: @unchecked Sendable {
	
	private let lock = NSLock()
	private var collectedValues: [Value] = []
	
	var values: [Value] {
		lock.withLock { collectedValues }
	}
	
	func append(_ value: Value) {
		lock.withLock { collectedValues.append(value) }
	}
	
}
