import Foundation
import Combine

public extension AnyPublisher {
	
	/// Returns a publisher that emits the given value once and finishes, for every subscriber.
	///
	/// - Parameter result: The value to emit.
	/// - Returns: A deferred publisher that emits `result` and finishes.
	static func wrap(_ result: Output) -> Self {
		Deferred {
			Future { promise in
				promise(.success(result))
			}
		}.eraseToAnyPublisher()
	}
	
	/// Returns a publisher that computes the value on a global queue and emits it once.
	///
	/// The value is computed for every subscriber, when it subscribes. The value
	/// and the completion are delivered on the global queue, so the computation and the value must be `Sendable`.
	///
	/// ```swift
	/// AnyPublisher<Data, Never>.wrapAsync(qos: .utility, compress(data))
	/// ```
	///
	/// - Parameters:
	///   - qos: The quality of service of the global queue the value is computed on.
	///   - result: The expression that computes the value.
	/// - Returns: A deferred publisher that emits the computed value and finishes.
	static func wrapAsync(
		qos: DispatchQoS.QoSClass = .default,
		_ result: @autoclosure @escaping @Sendable () -> Output
	) -> Self where Output: Sendable {
		Deferred {
			Just(())
				.receive(on: DispatchQueue.global(qos: qos))
				.map { _ in result() }
				.setFailureType(to: Failure.self)
		}.eraseToAnyPublisher()
	}
	
}
