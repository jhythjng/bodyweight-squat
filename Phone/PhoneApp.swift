import SwiftUI

@main
struct PhoneApp: App {
    @StateObject private var library = Library()

    var body: some Scene {
        WindowGroup {
            NavigationStack { HomeView() }
                .environmentObject(library)
                .preferredColorScheme(.dark)
                .tint(.white)
        }
    }
}
