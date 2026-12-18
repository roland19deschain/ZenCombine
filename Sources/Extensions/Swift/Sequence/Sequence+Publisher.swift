import Combine

public extension Sequence where Element: Publisher {
	
	/// A publisher that emits the values of all publishers of the sequence as they arrive.
	///
	/// The publisher finishes when all publishers finish and fails when one of them fails.
	///
	/// ```swift
	/// [firstPublisher, secondPublisher].merge
	/// 	.sink { print($0) }
	/// ```
	var merge: Publishers.MergeMany<Element> {
		Publishers.MergeMany(self)
	}
	
}
