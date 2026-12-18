import XCTest
import Combine
@testable import ZenCombine

final class CancellablesBagTests: XCTestCase {
	
	// MARK: - Store / Remove
	
	func testStoreAndRemove() {
		let bag = CancellablesBag()
		XCTAssertTrue(bag.isEmpty)
		let first = AnyCancellable {}
		let second = AnyCancellable {}
		bag.store(first)
		bag.store(second, AnyCancellable {})
		XCTAssertFalse(bag.isEmpty)
		bag.remove([first, second])
		XCTAssertFalse(bag.isEmpty)
		bag.cancelAll()
		XCTAssertTrue(bag.isEmpty)
	}
	
	// MARK: - Cancel
	
	func testCancelAllCancels() {
		let bag = CancellablesBag()
		var cancellations = 0
		bag.store(
			AnyCancellable { cancellations += 1 },
			AnyCancellable { cancellations += 1 }
		)
		bag.cancelAll()
		XCTAssertEqual(cancellations, 2)
	}
	
	func testCancellationHandlerCanUseBagFromAnotherThread() {
		// The cancellables used to be cancelled while the lock was held,
		// so a handler that waited for another thread using the bag deadlocked.
		let bag = CancellablesBag()
		var result: DispatchTimeoutResult?
		bag.store(
			AnyCancellable {
				let done = DispatchSemaphore(value: 0)
				DispatchQueue.global().async {
					_ = bag.isEmpty
					done.signal()
				}
				result = done.wait(timeout: .now() + 2)
			}
		)
		bag.cancelAll()
		XCTAssertEqual(result, .success)
	}
	
	func testRemovedCancellableIsNotCancelled() {
		let bag = CancellablesBag()
		var cancellations = 0
		let cancellable = AnyCancellable { cancellations += 1 }
		bag.store(cancellable)
		bag.remove(cancellable)
		bag.cancelAll()
		XCTAssertEqual(cancellations, 0)
		cancellable.cancel()
		XCTAssertEqual(cancellations, 1)
	}
	
	func testDeallocationCancels() {
		var cancellations = 0
		var bag: CancellablesBag? = CancellablesBag()
		AnyCancellable { cancellations += 1 }.store(in: bag)
		bag = nil
		XCTAssertNil(bag)
		XCTAssertEqual(cancellations, 1)
	}
	
	func testSubscriptionStoredInBagReceivesValues() {
		let bag = CancellablesBag()
		let subject = PassthroughSubject<Int, Never>()
		var received: [Int] = []
		subject
			.sink { received.append($0) }
			.store(in: bag)
		subject.send(1)
		bag.cancelAll()
		subject.send(2)
		XCTAssertEqual(received, [1])
	}
	
	func testStoreInNilBagDoesNotRetain() {
		var cancellations = 0
		let bag: CancellablesBag? = nil
		AnyCancellable { cancellations += 1 }.store(in: bag)
		XCTAssertEqual(cancellations, 1)
	}
	
	func testConcurrentAccess() {
		let bag = CancellablesBag()
		DispatchQueue.concurrentPerform(iterations: 1_000) { _ in
			bag.store(AnyCancellable {})
		}
		XCTAssertFalse(bag.isEmpty)
		bag.cancelAll()
		XCTAssertTrue(bag.isEmpty)
	}
	
}
