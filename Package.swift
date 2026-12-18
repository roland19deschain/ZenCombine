// swift-tools-version: 6.4

import PackageDescription

let package = Package(
	name: "ZenCombine",
	platforms: [
		.iOS(.v26),
		.tvOS(.v26),
		.macOS(.v26),
		.watchOS(.v26)
	],
	products: [
		.library(
			name: "ZenCombine",
			type: .static,
			targets: ["ZenCombine"]
		)
	],
	dependencies: [],
	targets: [
		.target(
			name: "ZenCombine",
			dependencies: [],
			path: "Sources/"
		),
		.testTarget(
			name: "ZenCombineTests",
			dependencies: ["ZenCombine"],
			path: "Tests/"
		)
	],
	swiftLanguageModes: [.v6]
)
