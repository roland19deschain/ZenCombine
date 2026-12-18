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
	
	// MARK: - Helpers
	
	/// Returns the values the publisher emits synchronously on subscription.
	private func values<P: Publisher>(of publisher: P) -> [P.Output] where P.Failure == Never {
		var values: [P.Output] = []
		let cancellable = publisher.sink { values.append($0) }
		cancellable.cancel()
		return values
	}
	
}
