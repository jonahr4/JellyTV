import SwiftUI

@main
struct JellyTVApp: App {
    @State private var model = AppModel.live()
    @State private var settings = AppSettings.live()

    var body: some Scene {
        WindowGroup {
            switch model.phase {
            case .signedOut: SignInView(model: model)
            case .signedIn(let service): RootView(service: service) { await model.signOut() }.environment(settings)
            }
        }
    }
}
