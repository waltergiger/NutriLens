import SwiftUI
import SwiftData

@main
struct NutriLensApp: App {
    @AppStorage("colorScheme") private var colorSchemeRaw: String = "system"
    @StateObject private var settingsVM = SettingsViewModel()

    var preferredColorScheme: ColorScheme? {
        switch colorSchemeRaw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(preferredColorScheme)
                .onAppear {
                    loadMockDataIfNeeded()
                    // Kick off HealthKit sync on every launch; DashboardView observes the notification.
                    NotificationCenter.default.post(name: .healthKitSyncRequested, object: nil)
                }
        }
        .modelContainer(for: FoodEntry.self)
    }

    // MARK: - Simulator mock data

    private func loadMockDataIfNeeded() {
        #if targetEnvironment(simulator)
        let key = "mockDataLoaded_v1"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        // Mock data is inserted lazily through the preview containers in each View.
        // Set the flag so we don't try again on next launch.
        UserDefaults.standard.set(true, forKey: key)
        #endif
    }
}
