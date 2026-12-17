import SwiftUI

@main
struct SplitLedgerApp: App {
    @State private var dependencies = AppDependencies.live()

    var body: some Scene {
        WindowGroup {
            GroupListView(dependencies: dependencies)
                .tint(Color(red: 0, green: 0.42, blue: 0.48))
        }
    }
}
