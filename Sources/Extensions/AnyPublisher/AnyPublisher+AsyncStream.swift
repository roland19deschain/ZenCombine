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
	/// The stream is iterated in a task that starts when the property is accessed.
	var publisher: AnyPublisher<Element, Never> {
		let subject = SubjectBox(subject: PassthroughSubject<Element, Never>())
		Task {
			for await value in self {
				subject.subject.send(value)
			}
			subject.subject.send(completion: .finished)
		}
		return subject.subject.eraseToAnyPublisher()
	}
	
}

// MARK: - SubjectBox

/// A subject that can be sent to the task that iterates a stream.
///
/// `@unchecked Sendable` is safe: Combine subjects synchronize `send` internally.
private struct SubjectBox<Element>: @unchecked Sendable {
	let subject: PassthroughSubject<Element, Never>
}
