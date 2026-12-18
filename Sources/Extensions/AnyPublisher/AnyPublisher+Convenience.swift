import Foundation
import Combine

public extension AnyPublisher {
	
	/// A publisher that emits `()` once and finishes.
	///
	/// ```swift
	/// func save() -> AnyPublisher<Void, Error> {
	/// 	.justVoid
	/// }
	/// ```
	static var justVoid: AnyPublisher<Void, Failure> {
		Just(()).setFailureType(
			to: Failure.self
		).eraseToAnyPublisher()
	}
	
	/// A publisher that emits `true` once and finishes.
	static var justTrue: AnyPublisher<Bool, Failure> {
		Just(true).setFailureType(
			to: Failure.self
		).eraseToAnyPublisher()
	}
	
	/// A publisher that emits `false` once and finishes.
	static var justFalse: AnyPublisher<Bool, Failure> {
		Just(false).setFailureType(
			to: Failure.self
		).eraseToAnyPublisher()
	}
	
	/// Returns a publisher that immediately fails with the given error.
	///
	/// ```swift
	/// AnyPublisher<Int, URLError>.fail(URLError(.notConnectedToInternet))
	/// ```
	///
	/// - Parameter error: The error the publisher fails with.
	/// - Returns: A publisher that fails without emitting values.
	static func fail(_ error: Failure) -> Self {
		Fail(error: error).eraseToAnyPublisher()
	}
	
	/// Returns a publisher that emits the given value once and finishes.
	///
	/// ```swift
	/// AnyPublisher<Int, Error>.just(42)
	/// ```
	///
	/// - Parameter output: The value to emit.
	/// - Returns: A publisher that emits `output` and finishes.
	static func just(_ output: Output) -> Self {
		Just(output).setFailureType(
			to: Failure.self
		).eraseToAnyPublisher()
	}
	
}

public extension AnyPublisher where Output: ExpressibleByNilLiteral {
	
	/// A publisher that emits `nil` once and finishes.
	static var justNil: AnyPublisher<Output, Failure> {
		Just(nil).setFailureType(
			to: Failure.self
		).eraseToAnyPublisher()
	}
	
}
