import SwiftUI
import BackgroundTasks

@main
struct ApprovalTrackerApp: App {
    @State private var viewModel = ApprovalViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(viewModel)
        }
        .backgroundTask(.appRefresh(ApprovalViewModel.bgTaskIdentifier)) {
            await viewModel.fetchAndStore()
            await viewModel.scheduleBackgroundRefresh()
        }
    }
}
