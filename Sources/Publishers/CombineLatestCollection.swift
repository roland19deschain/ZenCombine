import Foundation
import Combine

/// A publisher that combines the latest values of a collection of publishers into an array.
///
/// The publisher emits an array, in the order of the collection, every time one of the publishers emits
/// a value, once all of them have emitted at least one value. It finishes when all publishers finish
/// and fails as soon as one of them fails, cancelling the others. An empty collection finishes immediately.
///
/// The publishers are subscribed to when the subscriber requests values for the first time.
/// If the subscriber has no demand, only the latest combination is kept and delivered when it requests more.
///
/// ```swift
/// CombineLatestCollection([first, second])
/// 	.sink { values in print(values) }
/// ```
public struct CombineLatestCollection<Publishers> where
Publishers: Collection,
Publishers.Element: Publisher
{
	// MARK: - Type Definition
	
	/// The array of the latest values of the publishers, in the order of the collection.
	public typealias Output = [Publishers.Element.Output]
	/// The failure type of the publishers.
	public typealias Failure = Publishers.Element.Failure
	
	// MARK: - Stored Properties
	
	private let publishers: Publishers
	
	// MARK: - Life Cycle
	
	/// Creates a publisher that combines the latest values of the given publishers.
	///
	/// - Parameter publishers: The publishers to combine.
	public init(_ publishers: Publishers) {
		self.publishers = publishers
	}
	
}

// MARK: - Publisher

extension CombineLatestCollection: Publisher {
	
	public func receive<S>(subscriber: S) where
	S: Subscriber,
	S.Failure == Failure,
	S.Input == Output {
		let subscription = Subscription(
			publishers: publishers,
			subscriber: subscriber
		)
		subscriber.receive(subscription: subscription)
	}
	
}

// MARK: - Equatable

extension CombineLatestCollection: Equatable where Publishers: Equatable {}

// MARK: - Sendable

extension CombineLatestCollection: Sendable where Publishers: Sendable {}

// MARK: - Subscription

extension CombineLatestCollection {
	
	/// The subscription of a subscriber to a `CombineLatestCollection`.
	///
	/// The events of the publishers are processed and delivered to the subscriber while a recursive lock is held,
	/// so the subscriber receives them one at a time and can request more values from its callbacks.
	///
	/// `@unchecked Sendable` is safe: the mutable state is accessed only while `lock` is held.
	public final class Subscription<Subscriber>: Combine.Subscription, @unchecked Sendable
	where
	Subscriber: Combine.Subscriber,
	Subscriber.Failure == Failure,
	Subscriber.Input == Output
	{
		// MARK: - Stored Properties
		
		private let lock = NSRecursiveLock()
		/// The publishers to subscribe to, until the first request.
		private var publishers: Publishers?
		/// The subscriber, until the subscription is cancelled or completed.
		private var subscriber: Subscriber?
		private var upstream: [AnyCancellable] = []
		/// The latest value of every publisher, `nil` until the publisher emits.
		private var values: [Publishers.Element.Output?] = []
		private var receivedValuesCount = 0
		private var finishedPublishersCount = 0
		private var demand: Subscribers.Demand = .none
		/// The latest combination that has not been delivered because of the lack of demand.
		private var pendingOutput: Output?
		/// The completion that waits for the pending combination to be delivered.
		private var pendingCompletion: Subscribers.Completion<Failure>?
		
		// MARK: - Life Cycle
		
		fileprivate init(
			publishers: Publishers,
			subscriber: Subscriber
		) {
			self.publishers = publishers
			self.subscriber = subscriber
		}
		
		// MARK: - Subscription
		
		public func request(_ demand: Subscribers.Demand) {
			lock.withLock {
				guard subscriber != nil, demand > 0 else {
					return
				}
				self.demand += demand
				if let publishers {
					self.publishers = nil
					subscribe(to: publishers)
				} else {
					deliverPendingEvents()
				}
			}
		}
		
		public func cancel() {
			lock.withLock {
				terminate()
			}
		}
		
	}
	
}

// MARK: - Subscription / Upstream

private extension CombineLatestCollection.Subscription {
	
	/// Subscribes to the publishers. Must be called while the lock is held.
	func subscribe(to publishers: Publishers) {
		guard !publishers.isEmpty else {
			pendingCompletion = .finished
			deliverPendingEvents()
			return
		}
		values = Array(
			repeating: nil,
			count: publishers.count
		)
		for (index, publisher) in publishers.enumerated() {
			// A publisher can emit or fail synchronously and terminate the subscription.
			guard subscriber != nil else {
				return
			}
			let cancellable = publisher.sink(
				receiveCompletion: { [weak self] completion in
					self?.receive(completion: completion)
				},
				receiveValue: { [weak self] value in
					self?.receive(value, at: index)
				}
			)
			if subscriber == nil {
				cancellable.cancel()
			} else {
				upstream.append(cancellable)
			}
		}
	}
	
	/// Stores the value of the publisher at the given index and delivers the new combination.
	func receive(
		_ value: Publishers.Element.Output,
		at index: Int
	) {
		lock.withLock {
			guard subscriber != nil else {
				return
			}
			if case .none = values[index] {
				receivedValuesCount += 1
			}
			values[index] = value
			guard receivedValuesCount == values.count else {
				return
			}
			pendingOutput = values.compactMap { $0 }
			deliverPendingEvents()
		}
	}
	
	/// Fails immediately on a failure, finishes when all publishers finish.
	func receive(completion: Subscribers.Completion<Subscriber.Failure>) {
		lock.withLock {
			guard subscriber != nil else {
				return
			}
			switch completion {
			case .failure:
				pendingOutput = nil
				pendingCompletion = completion
			case .finished:
				finishedPublishersCount += 1
				guard finishedPublishersCount == values.count else {
					return
				}
				pendingCompletion = completion
			}
			deliverPendingEvents()
		}
	}
	
}

// MARK: - Subscription / Downstream

private extension CombineLatestCollection.Subscription {
	
	/// Delivers the pending combination if there is demand, then the pending completion.
	/// Must be called while the lock is held.
	func deliverPendingEvents() {
		while demand > 0, let output = pendingOutput, let subscriber {
			pendingOutput = nil
			demand -= 1
			demand += subscriber.receive(output)
		}
		guard pendingOutput == nil, let completion = pendingCompletion, let subscriber else {
			return
		}
		terminate()
		subscriber.receive(completion: completion)
	}
	
	/// Releases the subscriber and cancels the subscriptions to the publishers.
	/// Must be called while the lock is held.
	func terminate() {
		subscriber = nil
		publishers = nil
		pendingOutput = nil
		pendingCompletion = nil
		let upstream = upstream
		self.upstream = []
		upstream.forEach {
			$0.cancel()
		}
	}
	
}
