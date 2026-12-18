import Foundation
import Combine

public extension AnyCancellable {
	
	/// Stores the cancellable in the bag.
	///
	/// ```swift
	/// publisher
	/// 	.sink { print($0) }
	/// 	.store(in: bag)
	/// ```
	///
	/// - Parameter bag: The bag to keep the cancellable in.
	func store(in bag: CancellablesBag) {
		bag.store(self)
	}
	
	/// Stores the cancellable in the bag, if there is one.
	///
	/// If `bag` is `nil`, the cancellable is not retained and is cancelled when it is deallocated.
	/// It is convenient with a weakly captured owner: `.store(in: self?.bag)`.
	///
	/// - Parameter bag: The bag to keep the cancellable in.
	func store(in bag: CancellablesBag?) {
		bag?.store(self)
	}
	
}
