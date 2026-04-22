import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var vm = SettingsViewModel()
    @State private var showClearDataConfirmation = false
    @State private var showExportSheet = false
    @State private var exportCSV = ""
    @State private var showTDEEAlert = false
    @State private var calculatedTDEE: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                calorieGoalsSection
                macroSplitSection
                profileSection
                preferencesSection
                dataSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .alert("Suggested Budget", isPresented: $showTDEEAlert) {
                Button("Apply \(Int(calculatedTDEE)) kcal") {
                    vm.dailyCalorieBudget = calculatedTDEE
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Based on your profile, your estimated daily energy need is \(Int(calculatedTDEE)) kcal.")
            }
            .confirmationDialog("Clear Data", isPresented: $showClearDataConfirmation, titleVisibility: .visible) {
                Button("Clear All Data", role: .destructive) { clearAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all food entries.")
            }
            .sheet(isPresented: $showExportSheet) {
                ShareSheet(items: [exportCSV])
            }
        }
    }

    // MARK: - Sections

    private var calorieGoalsSection: some View {
        Section {
            HStack {
                Text("Daily Budget")
                Spacer()
                TextField("kcal", value: $vm.dailyCalorieBudget, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("kcal").foregroundColor(.secondary)
            }
            if !vm.calorieBudgetIsValid {
                Text("Budget must be between 800 and 9,999 kcal")
                    .font(.caption)
                    .foregroundColor(.red)
            }
        } header: {
            Text("Calorie Goal")
        } footer: {
            Text("This is the daily target shown on the Dashboard ring.")
        }
    }

    private var macroSplitSection: some View {
        Section {
            HStack {
                Label("Protein", systemImage: "circle.fill").foregroundColor(Color(red: 0.35, green: 0.55, blue: 0.96))
                Spacer()
                TextField("g", value: $vm.proteinTargetG, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("g").foregroundColor(.secondary)
            }
            HStack {
                Label("Carbs", systemImage: "circle.fill").foregroundColor(Color(red: 0.98, green: 0.76, blue: 0.0))
                Spacer()
                TextField("g", value: $vm.carbsTargetG, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("g").foregroundColor(.secondary)
            }
            HStack {
                Label("Fat", systemImage: "circle.fill").foregroundColor(Color(red: 0.91, green: 0.30, blue: 0.24))
                Spacer()
                TextField("g", value: $vm.fatTargetG, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("g").foregroundColor(.secondary)
            }
        } header: {
            Text("Macro Split Targets")
        } footer: {
            Text("= \(Int(vm.macroSplitKcal)) kcal equivalent")
                .foregroundColor(abs(vm.macroSplitKcal - vm.dailyCalorieBudget) < 50 ? .green : .secondary)
        }
    }

    private var profileSection: some View {
        Section {
            HStack {
                Text("Age")
                Spacer()
                TextField("years", value: $vm.age, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("yrs").foregroundColor(.secondary)
            }
            Picker("Biological Sex", selection: $vm.sex) {
                ForEach(BiologicalSex.allCases) { Text($0.rawValue).tag($0) }
            }
            HStack {
                Text("Weight")
                Spacer()
                TextField("kg", value: $vm.weightKg, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("kg").foregroundColor(.secondary)
            }
            HStack {
                Text("Height")
                Spacer()
                TextField("cm", value: $vm.heightCm, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Text("cm").foregroundColor(.secondary)
            }
            Picker("Activity Level", selection: $vm.activityLevel) {
                ForEach(ActivityLevel.allCases) { Text($0.rawValue).tag($0) }
            }

            Button {
                vm.calculateTDEE()
                calculatedTDEE = vm.dailyCalorieBudget
                showTDEEAlert = true
            } label: {
                Label("Calculate Suggested Budget", systemImage: "bolt.circle")
                    .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
            }
        } header: {
            Text("Personal Profile")
        } footer: {
            Text("Used for TDEE estimation only. Not stored on external servers.")
        }
    }

    private var preferencesSection: some View {
        Section("App Preferences") {
            Toggle("Haptic Feedback", isOn: $vm.hapticsEnabled)
                .tint(Color(red: 0.18, green: 0.80, blue: 0.44))

            Picker("Units", selection: $vm.preferredUnits) {
                ForEach(Units.allCases) { Text($0.rawValue).tag($0) }
            }

            Toggle(isOn: Binding(
                get: { vm.colorSchemeRaw == "dark" },
                set: { vm.colorSchemeRaw = $0 ? "dark" : "system" }
            )) {
                Label("Dark Mode", systemImage: vm.colorSchemeRaw == "dark" ? "moon.fill" : "moon")
            }
            .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
    }

    private var dataSection: some View {
        Section("Data Management") {
            Button {
                do {
                    let repo = FoodLogRepository(context: modelContext)
                    exportCSV = try repo.exportCSV()
                    showExportSheet = true
                } catch {
                    // handle silently
                }
            } label: {
                Label("Export Diary as CSV", systemImage: "square.and.arrow.up")
            }

            Button(role: .destructive) {
                showClearDataConfirmation = true
            } label: {
                Label("Clear All Data…", systemImage: "trash")
            }
        }
    }

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: appVersion)
            LabeledContent("Build", value: appBuild)
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    private var appBuild: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
    }

    // MARK: - Actions

    private func clearAllData() {
        let start = Calendar.current.date(byAdding: .year, value: -10, to: Date())!
        let end = Date()
        let repo = FoodLogRepository(context: modelContext)
        try? repo.deleteAll(in: start...end)
    }
}

// MARK: - ShareSheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
