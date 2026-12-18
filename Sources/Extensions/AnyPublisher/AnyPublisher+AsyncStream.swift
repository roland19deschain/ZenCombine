import Foundation
import Combine

public extension AnyPublisher where Output: Sendable {
	
	/// An asynchronous stream of the values of the publisher.
	///
	/// The stream subscribes to the publisher when it is created and finishes when the publisher completes.
	/// A failure finishes the stream without an error. Terminating the stream, for example by cancelling
	/// the task that iterates it, cancels the subscription.
	///
	/// ```swift
	/// for await value in publisher.asyncStream {
	/// 	print(value)
	/// }
	/// ```
	var asyncStream: AsyncStream<Output> {
		AsyncStream { continuation in
			let bag = CancellablesBag()
			sink(
				receiveCompletion: { _ in continuation.finish() },
				receiveValue: { continuation.yield($0) }
			).store(in: bag)
			continuation.onTermination = { _ in
				bag.cancelAll()
			}
		}
	}
	
}

public extension AsyncStream where Element: Sendable {
	
	/// A publisher that emits the elements of the stream and finishes when the stream finishes.
	///
	/// The stream is iterated in a task that starts when the first subscriber requests values, so no element
	/// is lost before the subscription. Subscribers of the same publisher share the iteration and receive
	/// the elements emitted after they subscribe; the demand of every subscriber is honored by buffering.
	/// When all subscribers cancel, the task is cancelled, which terminates the stream.
	///
	/// ```swift
	/// let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
	/// let cancellable = stream.publisher.sink { print($0) }
	/// continuation.yield(1) // prints 1
	/// ```
	///
	/// - Warning: `AsyncStream` supports a single consumer: subscribe to the publisher of a stream from one
	///   `publisher` access only. Iterating the same stream from several tasks traps.
	var publisher: AnyPublisher<Element, Never> {
		let stream = self
		return Deferred { () -> Publishers.HandleEvents<PassthroughSubject<Element, Never>> in
			let subject = PassthroughSubject<Element, Never>()
			let iteration = AsyncStreamIteration(
				stream: stream,
				subject: SubjectBox(subject: subject)
			)
			return subject.handleEvents(
				receiveCancel: { iteration.cancel() },
				receiveRequest: { _ in iteration.start() }
			)
		}
		.share()
		.buffer(
			size: .max,
			prefetch: .keepFull,
			whenFull: .dropOldest
		)
		.eraseToAnyPublisher()
	}
	
}

// MARK: - SubjectBox

/// A subject that can be sent to the task that iterates a stream.
///
/// `@unchecked Sendable` is safe: Combine subjects synchronize `send` internally.
private struct SubjectBox<Element>: @unchecked Sendable {
	let subject: PassthroughSubject<Element, Never>
}

// MARK: - AsyncStreamIteration

/// Iterates a stream in a task and sends its elements to a subject.
///
/// `@unchecked Sendable` is safe: the mutable state is accessed only while `lock` is held.
private final class AsyncStreamIteration<Element: Sendable>: @unchecked Sendable {
	
	// MARK: - Stored Properties
	
	private let stream: AsyncStream<Element>
	private let subject: SubjectBox<Element>
	private let lock = NSLock()
	private var task: Task<Void, Never>?
	private var isCancelled = false
	
	// MARK: - Life Cycle
	
	init(
		stream: AsyncStream<Element>,
		subject: SubjectBox<Element>
	) {
		self.stream = stream
		self.subject = subject
	}
	
	// MARK: - Controls
	
	/// Starts iterating the stream, unless the iteration has already started or has been cancelled.
	func start() {
		lock.withLock {
			guard task == nil, !isCancelled else {
				return
			}
			let stream = stream
			let subject = subject
			task = Task {
				for await element in stream {
					subject.subject.send(element)
				}
				subject.subject.send(completion: .finished)
			}
		}
	}
	
	/// Cancels the iteration, which terminates the stream.
	func cancel() {
		lock.withLock {
			isCancelled = true
			task?.cancel()
		}
	}
	
}
