import SwiftUI

@main
struct WatchApp: App {
    @StateObject private var link: PhoneLink
    @StateObject private var trainer: Trainer

    init() {
        let link = PhoneLink()
        _link = StateObject(wrappedValue: link)
        _trainer = StateObject(wrappedValue: Trainer { link.save($0) })
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(link)
                .environmentObject(trainer)
        }
    }
}
