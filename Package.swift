// swift-tools-version:5.9
// 화면이 없는 공용 코드만 `swift test`로 검사하기 위한 파일입니다. 앱은 BodyweightSquat.xcodeproj로 엽니다.
import PackageDescription

let package = Package(
    name: "Core",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    targets: [
        .target(name: "Core", path: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["Core"], path: "Tests/CoreTests"),
    ]
)
