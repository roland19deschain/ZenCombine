import Combine

public extension Publisher {
	
	/// A publisher that finishes instead of failing.
	///
	/// ```swift
	/// URLSession.shared.dataTaskPublisher(for: url)
	/// 	.map(\.data)
	/// 	.dropError // AnyPublisher<Data, Never>
	/// ```
	var dropError: AnyPublisher<Output, Never> {
		`catch` { _ in
			Empty<Output, Never>()
		}.eraseToAnyPublisher()
	}
	
	/// A publisher that replaces every value with `()`.
	var mapToVoid: Publishers.Map<Self, Void> {
		map { _ in () }
	}
	
}

public extension Publisher where Failure == Never {
	
	/// Returns a publisher with the failure type required in the context.
	///
	/// ```swift
	/// func load() -> AnyPublisher<Int, URLError> {
	/// 	Just(42).promoteError()
	/// }
	/// ```
	///
	/// - Returns: The same publisher with the failure type `T`.
	func promoteError<T>() -> AnyPublisher<Output, T> where T: Error {
		setFailureType(to: T.self).eraseToAnyPublisher()
	}
	
}
