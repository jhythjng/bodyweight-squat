import HealthKit
import SwiftUI
import WatchKit

@main
struct WatchApp: App {
    @WKApplicationDelegateAdaptor private var delegate: WatchDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(delegate.link)
                .environmentObject(delegate.trainer)
        }
    }
}

final class WatchDelegate: NSObject, WKApplicationDelegate {
    let link = PhoneLink()
    private(set) lazy var trainer = Trainer(link: link)

    func applicationDidFinishLaunching() { _ = trainer }

    /// 폰에서 시작을 누르면 시스템이 이 앱을 열고 부른다.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        DispatchQueue.main.async { self.trainer.open() }
    }
}
