import SwiftUI

@main
struct MetraETAApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView(
                viewModel: HomeViewModel(
                    repository: ArrivalRepository.live
                )
            )
        }
    }
}
