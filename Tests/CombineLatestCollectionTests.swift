import XCTest
import Combine
@testable import ZenCombine

final class CombineLatestCollectionTests: XCTestCase {
	
	// MARK: - Nested Types
	
	private struct TestError: Error, Equatable {}
	
	// MARK: - Tests
	
	func testSubscriptionIsReceivedBeforeValues() {
		// The publishers used to be subscribed to in the initializer of the subscription,
		// so synchronous values and the completion arrived before the subscription.
		let subscriber = RecordingSubscriber<[Int], Never>()
		[Just(1), Just(2)].combineLatest.subscribe(subscriber)
		XCTAssertEqual(subscriber.events, [.subscription, .value([1, 2]), .finished])
	}
	
	func testSeveralFailuresSendSingleCompletion() {
		// Every failure used to be forwarded, so the subscriber received several completions.
		let first = PassthroughSubject<Int, TestError>()
		let second = PassthroughSubject<Int, TestError>()
		let subscriber = RecordingSubscriber<[Int], TestError>()
		[first, second].combineLatest.subscribe(subscriber)
		first.send(completion: .failure(TestError()))
		second.send(completion: .failure(TestError()))
		XCTAssertEqual(subscriber.events, [.subscription, .failed])
	}
	
	func testFailureCancelsOtherPublishers() {
		// The other publishers used to stay subscribed after a failure.
		let first = PassthroughSubject<Int, TestError>()
		let second = PassthroughSubject<Int, TestError>()
		var isSecondCancelled = false
		let cancellable = [
			first.eraseToAnyPublisher(),
			second.handleEvents(receiveCancel: { isSecondCancelled = true }).eraseToAnyPublisher()
		].combineLatest.sink(
			receiveCompletion: { _ in },
			receiveValue: { _ in }
		)
		first.send(completion: .failure(TestError()))
		XCTAssertTrue(isSecondCancelled)
		cancellable.cancel()
	}
	
	func testEmptyCollectionFinishes() {
		// An empty collection used to never complete.
		let subscriber = RecordingSubscriber<[Int], Never>()
		[PassthroughSubject<Int, Never>]().combineLatest.subscribe(subscriber)
		XCTAssertEqual(subscriber.events, [.subscription, .finished])
	}
	
	func testDemandIsHonored() {
		// The demand used to be ignored: every combination was delivered.
		let first = PassthroughSubject<Int, Never>()
		let second = PassthroughSubject<Int, Never>()
		let subscriber = RecordingSubscriber<[Int], Never>(initialDemand: .max(1))
		[first, second].combineLatest.subscribe(subscriber)
		first.send(1)
		second.send(2)
		first.send(3)
		first.send(4)
		XCTAssertEqual(subscriber.events, [.subscription, .value([1, 2])])
		// Only the latest combination is kept until the subscriber requests more.
		subscriber.request(.max(1))
		XCTAssertEqual(subscriber.events, [.subscription, .value([1, 2]), .value([4, 2])])
	}
	
	func testCompletionWaitsForPendingValue() {
		let first = PassthroughSubject<Int, Never>()
		let subscriber = RecordingSubscriber<[Int], Never>(initialDemand: .none)
		[first].combineLatest.subscribe(subscriber)
		subscriber.request(.max(1))
		first.send(1)
		first.send(2)
		first.send(completion: .finished)
		XCTAssertEqual(subscriber.events, [.subscription, .value([1])])
		subscriber.request(.max(1))
		XCTAssertEqual(subscriber.events, [.subscription, .value([1]), .value([2]), .finished])
	}
	
	func testCancelStopsDelivery() {
		let first = PassthroughSubject<Int, Never>()
		let subscriber = RecordingSubscriber<[Int], Never>()
		[first].combineLatest.subscribe(subscriber)
		first.send(1)
		subscriber.cancel()
		first.send(2)
		XCTAssertEqual(subscriber.events, [.subscription, .value([1])])
	}
	
	func testConcurrentValues() {
		// Subjects synchronize `send` internally, so they can be used from several threads.
		nonisolated(unsafe) let subjects: [PassthroughSubject<Int, Never>] = (0..<4).map { _ in PassthroughSubject() }
		let subscriber = RecordingSubscriber<[Int], Never>()
		subjects.combineLatest.subscribe(subscriber)
		DispatchQueue.concurrentPerform(iterations: 4_000) { iteration in
			subjects[iteration % 4].send(iteration)
		}
		subjects.forEach { $0.send(completion: .finished) }
		XCTAssertEqual(subscriber.events.last, .finished)
		XCTAssertEqual(subscriber.events.filter { $0 == .finished }.count, 1)
	}
	
}

// MARK: - RecordingSubscriber

/// A subscriber that records the events it receives and requests values on demand.
private final class RecordingSubscriber<Input: Equatable, Failure: Error>: Subscriber, @unchecked Sendable {
	
	// MARK: - Nested Types
	
	enum Event: Equatable {
		case subscription
		case value(Input)
		case finished
		case failed
	}
	
	// MARK: - Stored Properties
	
	private let lock = NSRecursiveLock()
	private var recordedEvents: [Event] = []
	private var subscription: Subscription?
	private let initialDemand: Subscribers.Demand
	
	// MARK: - Computed Properties
	
	var events: [Event] {
		lock.withLock { recordedEvents }
	}
	
	// MARK: - Life Cycle
	
	init(initialDemand: Subscribers.Demand = .unlimited) {
		self.initialDemand = initialDemand
	}
	
	// MARK: - Controls
	
	func request(_ demand: Subscribers.Demand) {
		lock.withLock { subscription }?.request(demand)
	}
	
	func cancel() {
		lock.withLock { subscription }?.cancel()
	}
	
	// MARK: - Subscriber
	
	func receive(subscription: Subscription) {
		lock.withLock {
			recordedEvents.append(.subscription)
			self.subscription = subscription
		}
		if initialDemand > 0 {
			subscription.request(initialDemand)
		}
	}
	
	func receive(_ input: Input) -> Subscribers.Demand {
		lock.withLock {
			recordedEvents.append(.value(input))
		}
		return .none
	}
	
	func receive(completion: Subscribers.Completion<Failure>) {
		lock.withLock {
			switch completion {
			case .finished:
				recordedEvents.append(.finished)
			case .failure:
				recordedEvents.append(.failed)
			}
		}
	}
	
}
