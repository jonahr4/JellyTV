import SwiftUI

@main
struct JellyTVApp: App {
    private let service = FakeJellyfinService.fromEnvironment()

    var body: some Scene {
        WindowGroup {
            if let service {
                RootView(service: service)
            } else {
                ContentUnavailableView(
                    "Not Connected",
                    systemImage: "server.rack",
                    description: Text("Signing in to a server isn't available yet.")
                )
            }
        }
    }
}
