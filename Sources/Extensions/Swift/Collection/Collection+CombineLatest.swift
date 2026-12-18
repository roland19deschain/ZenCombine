import Combine

public extension Collection where Element: Publisher {
	
	/// A publisher that combines the latest values of all publishers of the collection into an array.
	///
	/// The publisher emits an array, in the order of the collection, every time one of the publishers emits
	/// a value, once all of them have emitted at least one value.
	///
	/// ```swift
	/// [namePublisher, surnamePublisher].combineLatest
	/// 	.map { $0.joined(separator: " ") }
	/// ```
	var combineLatest: CombineLatestCollection<Self> {
		CombineLatestCollection(self)
	}
	
}
