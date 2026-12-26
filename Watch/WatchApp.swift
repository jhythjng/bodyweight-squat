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

    func applicationDidFinishLaunching() {
        _ = trainer
        #if targetEnvironment(simulator)
        trainer.startForCheck()
        #endif
    }

    /// 폰에서 시작을 누르면 시스템이 이 앱을 열고 부른다.
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        DispatchQueue.main.async { self.trainer.open() }
    }

    /// 폰이 맡겨 둔 명령을 받으라고 깨웠다. 애플 건강에서 지울 시간을 두고 끝낸다.
    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            backgroundTasks.forEach { $0.setTaskCompletedWithSnapshot(false) }
        }
    }
}
