import SwiftUI

@main
struct MinutnikApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var launching: Bool
    private let environment: AppEnvironment

    init() {
        environment = AppEnvironment.current
        environment.cancelAlertsOfKilledSession()
        environment.removeLegacyHistory()
        _launching = State(initialValue: environment.launchSky > .zero)
    }

    var body: some Scene {
        WindowGroup {
            StartView(environment: environment)
                .overlay {
                    if launching {
                        LaunchSky()
                            .environment(\.palette, environment.palette)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: endLaunch)
                            .transition(.opacity)
                    }
                }
                .task {
                    guard launching else { return }
                    try? await Task.sleep(for: environment.launchSky)
                    endLaunch()
                }
                .onChange(of: scenePhase) { _, phase in
                    Log.navigation.notice("scenePhase: \(String(describing: phase), privacy: .public)")
                }
        }
    }

    private func endLaunch() {
        withAnimation(.easeOut(duration: 0.8)) { launching = false }
    }
}
