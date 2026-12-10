import SwiftUI

@main
struct RiwaAlMuslimApp: App {
    init() {
        RiwaNotificationManager.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .task {
                    await RiwaStoreKitManager.shared.startTransactionListener()
                }
        }
    }
}
