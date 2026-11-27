// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "WorkflowCore", platforms: [.iOS(.v17), .macOS(.v13)], products: [.library(name: "WorkflowCore", targets: ["WorkflowCore"])], targets: [.target(name: "WorkflowCore"), .testTarget(name: "WorkflowCoreTests", dependencies: ["WorkflowCore"])])
