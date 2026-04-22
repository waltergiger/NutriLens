import SwiftUI

struct ContentView: View {
    private enum Tab {
        case scan
        case qr
        case dashboard
        case settings
    }

    @AppStorage("dailyCalorieBudget") private var dailyBudget: Double = 2000
    @State private var selectedTab: Tab = .dashboard

    var body: some View {
        TabView(selection: $selectedTab) {
            CameraView()
                .tag(Tab.scan)
                .tabItem {
                    Label("Scan", systemImage: "camera.viewfinder")
                }

            QRView()
                .tag(Tab.qr)
                .tabItem {
                    Label("QR", systemImage: "barcode.viewfinder")
                }

            DashboardView(dailyBudget: dailyBudget)
                .tag(Tab.dashboard)
                .tabItem {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tag(Tab.settings)
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
    }
}

#Preview {
    ContentView()
}
