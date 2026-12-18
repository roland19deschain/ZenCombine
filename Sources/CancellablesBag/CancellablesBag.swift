import Combine
import Foundation

/// A thread-safe container of cancellables that cancels them when it is deallocated.
///
/// Unlike `Set<AnyCancellable>`, the bag is a reference type: it can be shared, passed to other objects
/// and used from several threads at the same time.
///
/// ```swift
/// let bag = CancellablesBag()
/// publisher
/// 	.sink { print($0) }
/// 	.store(in: bag)
/// ```
///
/// `@unchecked Sendable` is safe: the cancellables are accessed only while the lock is held.
public final class CancellablesBag: @unchecked Sendable {
	
	// MARK: - Computed Properties / Introspection
	
	/// A Boolean value indicating whether the bag has no cancellables.
	public var isEmpty: Bool {
		synchronized {
			cancellables.isEmpty
		}
	}
	
	// MARK: - Stored Properties / Tools
	
	private var cancellables: Set<AnyCancellable> = []
	private let lock = NSRecursiveLock()
	
	// MARK: - Life Cycle
	
	/// Creates an empty bag.
	public init() {}
	
	deinit {
		cancelAll()
	}
	
}

// MARK: - Controls / Store

public extension CancellablesBag {
	
	/// Adds the cancellable to the bag.
	///
	/// - Parameter cancellable: The cancellable to keep until the bag is cancelled or deallocated.
	func store(_ cancellable: AnyCancellable) {
		synchronized {
			cancellables.insert(cancellable)
		}
	}
	
	/// Adds the cancellables to the bag.
	///
	/// - Parameter cancellables: The cancellables to keep until the bag is cancelled or deallocated.
	func store(_ cancellables: [AnyCancellable]) {
		synchronized {
			self.cancellables.formUnion(cancellables)
		}
	}
	
	/// Adds the cancellables to the bag.
	///
	/// ```swift
	/// bag.store(
	/// 	first.sink { print($0) },
	/// 	second.sink { print($0) }
	/// )
	/// ```
	///
	/// - Parameter cancellables: The cancellables to keep until the bag is cancelled or deallocated.
	func store(_ cancellables: AnyCancellable...) {
		store(cancellables)
	}
	
}

// MARK: - Controls / Remove

public extension CancellablesBag {
	
	/// Removes the cancellable from the bag without cancelling it.
	///
	/// - Parameter cancellable: The cancellable to remove.
	func remove(_ cancellable: AnyCancellable) {
		synchronized {
			cancellables.remove(cancellable)
		}
	}
	
	/// Removes the cancellables from the bag without cancelling them.
	///
	/// - Parameter cancellables: The cancellables to remove.
	func remove(_ cancellables: [AnyCancellable]) {
		synchronized {
			self.cancellables.subtract(cancellables)
		}
	}
	
}

// MARK: - Controls / Cancel

public extension CancellablesBag {
	
	/// Cancels all cancellables and removes them from the bag.
	///
	/// The cancellables are removed while the lock is held and cancelled after it is released,
	/// so their cancellation handlers can use the bag, also from other threads.
	func cancelAll() {
		let cancellables: Set<AnyCancellable> = synchronized {
			let cancellables = self.cancellables
			self.cancellables.removeAll()
			return cancellables
		}
		cancellables.forEach {
			$0.cancel()
		}
	}
	
}

// MARK: - Synchronization

private extension CancellablesBag {
	
	/// Executes the closure while the lock is held.
	@discardableResult func synchronized<T>(
		_ execute: () throws -> T
	) rethrows -> T {
		lock.lock()
		defer {
			lock.unlock()
		}
		return try execute()
	}
	
}
