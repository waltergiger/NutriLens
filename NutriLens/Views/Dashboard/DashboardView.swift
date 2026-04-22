import SwiftUI

extension Notification.Name {
    static let foodEntryDidChange      = Notification.Name("foodEntryDidChange")
    static let healthKitSyncRequested  = Notification.Name("healthKitSyncRequested")
}

struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var vm: DashboardViewModel
    @AppStorage("dailyCalorieBudget") private var dailyBudget: Double = 2000
    @State private var showDatePicker = false
    @State private var showManualAdd = false
    @State private var manualAddMeal: Meal = .lunch

    init(dailyBudget: Double = 2000) {
        _vm = StateObject(wrappedValue: DashboardViewModel(dailyBudget: dailyBudget))
    }

    private var repository: FoodLogRepository { FoodLogRepository(context: modelContext) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Date navigation header
                    dateNavigationHeader

                    // Budget ring + macro pills
                    budgetSection

                    // Meal cards
                    ForEach(Meal.allCases) { meal in
                        MealCardView(
                            meal: meal,
                            entries: vm.entries(for: meal),
                            onDelete: { entry in
                                vm.delete(entry, from: repository)
                            },
                            onAddManually: {
                                manualAddMeal = meal
                                showManualAdd = true
                            }
                        )
                    }

                    // Apple Health data card
                    healthDataCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        vm.syncHealthData()
                    } label: {
                        if vm.isSyncingHealth {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Label("Sync Health", systemImage: "heart.fill")
                                .foregroundColor(.pink)
                        }
                    }
                    .disabled(!vm.isHealthKitAvailable || vm.isSyncingHealth)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        vm.selectedDate = Calendar.current.startOfDay(for: Date())
                        vm.loadEntries(from: repository)
                    } label: {
                        Text("Today")
                            .font(.subheadline.bold())
                    }
                    .disabled(Calendar.current.isDateInToday(vm.selectedDate))
                }
            }
            .onChange(of: vm.selectedDate) { _, _ in
                vm.loadEntries(from: repository)
                vm.syncHealthData()
            }
            .onChange(of: dailyBudget) { _, newBudget in
                vm.dailyBudget = newBudget
            }
            .onAppear {
                vm.dailyBudget = dailyBudget
                vm.loadEntries(from: repository)
                vm.syncHealthData()
            }
            .onReceive(NotificationCenter.default.publisher(for: .foodEntryDidChange)) { _ in
                vm.loadEntries(from: repository)
            }
            .onReceive(NotificationCenter.default.publisher(for: .healthKitSyncRequested)) { _ in
                vm.syncHealthData()
            }
            .sheet(isPresented: $showDatePicker) {
                datePickerSheet
            }
            .sheet(isPresented: $showManualAdd) {
                ManualFoodSearchView(preselectedMeal: manualAddMeal)
            }
        }
    }

    // MARK: - Sub-views

    private var dateNavigationHeader: some View {
        HStack(spacing: 16) {
            Button { vm.goToPreviousDay() } label: {
                Image(systemName: "chevron.left")
                    .font(.title3.bold())
                    .foregroundColor(.primary)
            }

            Button { showDatePicker = true } label: {
                VStack(spacing: 2) {
                    Text(vm.selectedDate.formatted(.dateTime.weekday(.wide)))
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    Text(vm.selectedDate.formatted(.dateTime.month(.wide).day()))
                        .font(.headline)
                }
            }
            .buttonStyle(.plain)

            Button {
                if vm.canGoToNextDay { vm.goToNextDay() }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.title3.bold())
                    .foregroundColor(vm.canGoToNextDay ? .primary : Color(.systemGray4))
            }
            .disabled(!vm.canGoToNextDay)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 20)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 2)
        .padding(.top, 8)
    }

    private var budgetSection: some View {
        VStack(spacing: 20) {
            // Ring uses effective budget (base + burned)
            BudgetRingView(consumed: vm.totalKcal, budget: vm.effectiveBudget)

            // Burned label under ring (only when HealthKit returned data)
            if vm.burnedKcal > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                    Text("\(Int(vm.burnedKcal)) kcal burned · budget \(Int(vm.dailyBudget)) + \(Int(vm.burnedKcal)) = \(Int(vm.effectiveBudget))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            // Macro pills
            HStack(spacing: 12) {
                MacroPill(label: "Protein", value: vm.totalProtein, unit: "g",
                          color: Color(red: 0.35, green: 0.55, blue: 0.96))
                MacroPill(label: "Carbs", value: vm.totalCarbs, unit: "g",
                          color: Color(red: 0.98, green: 0.76, blue: 0.0))
                MacroPill(label: "Fat", value: vm.totalFat, unit: "g",
                          color: Color(red: 0.91, green: 0.30, blue: 0.24))
                if vm.burnedKcal > 0 {
                    MacroPill(label: "Burned", value: vm.burnedKcal, unit: "kcal",
                              color: .orange)
                }
            }
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 2)
    }

    private var healthDataCard: some View {
        VStack(spacing: 12) {
            // Header row
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "heart.fill")
                        .foregroundColor(.pink)
                        .font(.subheadline)
                    Text("Apple Health")
                        .font(.headline)
                }
                Spacer()
                if vm.isSyncingHealth {
                    ProgressView().scaleEffect(0.8)
                } else {
                    Text(vm.lastHealthKitSync.map { $0.formatted(.relative(presentation: .named)) }
                         ?? "Not synced")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if !vm.isHealthKitAvailable {
                Text("Apple Health is not available on this device.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Divider()
                HStack(spacing: 0) {
                    HealthStatCell(
                        icon: "flame.fill",
                        iconColor: .orange,
                        value: vm.isSyncingHealth ? "—" : "\(Int(vm.burnedKcal))",
                        unit: "kcal",
                        label: "Active Cal."
                    )
                    Divider().frame(height: 44)
                    HealthStatCell(
                        icon: "figure.walk",
                        iconColor: Color(red: 0.18, green: 0.80, blue: 0.44),
                        value: vm.isSyncingHealth ? "—" : "\(Int(vm.stepCount))",
                        unit: "steps",
                        label: "Steps"
                    )
                    Divider().frame(height: 44)
                    HealthStatCell(
                        icon: "timer",
                        iconColor: Color(red: 0.35, green: 0.55, blue: 0.96),
                        value: vm.isSyncingHealth ? "—" : "\(Int(vm.exerciseMinutes))",
                        unit: "min",
                        label: "Exercise"
                    )
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 2)
        .padding(.bottom, 8)
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                "Select Date",
                selection: $vm.selectedDate,
                in: ...Calendar.current.startOfDay(for: Date()),
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
            .padding()
            .navigationTitle("Choose Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDatePicker = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - MacroPill

private struct MacroPill: View {
    let label: String
    let value: Double
    let unit: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(String(format: "%.0f\(unit)", value))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(color)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - HealthStatCell

private struct HealthStatCell: View {
    let icon: String
    let iconColor: Color
    let value: String
    let unit: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .font(.title3)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(unit)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }
}

// MARK: - ManualFoodSearchView

struct ManualFoodSearchView: View {
    private enum EntryMode: String, CaseIterable, Identifiable {
        case search = "Search"
        case custom = "Custom"

        var id: String { rawValue }
    }

    let preselectedMeal: Meal

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var mode: EntryMode = .search
    @State private var query = ""
    @State private var isSearching = false
    @State private var result: NutritionData?
    @State private var errorMessage: String?
    @State private var portionGrams: Double = 100
    @State private var selectedMeal: Meal
    @State private var customName = ""
    @State private var customPortionGrams: Double = 100
    @State private var customKcal: Double = 0
    @State private var customProtein: Double = 0
    @State private var customCarbs: Double = 0
    @State private var customSugar: Double = 0
    @State private var customFat: Double = 0
    @State private var customSaturatedFat: Double = 0
    @State private var customFiber: Double = 0
    @State private var customSodium: Double = 0

    init(preselectedMeal: Meal) {
        self.preselectedMeal = preselectedMeal
        _selectedMeal = State(initialValue: preselectedMeal)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Entry mode", selection: $mode) {
                        ForEach(EntryMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                mealSection

                switch mode {
                case .search:
                    searchSections
                case .custom:
                    customSections
                }

                if let err = errorMessage {
                    Section {
                        Text(err).foregroundColor(.red).font(.subheadline)
                    }
                }
            }
            .navigationTitle("Add Manually")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onSubmit(of: .text) { search() }
            .onChange(of: mode) { _, _ in
                errorMessage = nil
            }
        }
    }

    private var mealSection: some View {
        Section("Meal") {
            Picker("Meal", selection: $selectedMeal) {
                ForEach(Meal.allCases) { meal in
                    Text("\(meal.icon) \(meal.rawValue)").tag(meal)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    @ViewBuilder
    private var searchSections: some View {
        Section {
            HStack {
                TextField("Search food (e.g. banana)…", text: $query)
                    .autocorrectionDisabled()
                if isSearching {
                    ProgressView()
                } else {
                    Button(action: search) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                    }
                    .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        } footer: {
            Text("Search uses online nutrition databases and imports values per 100 g.")
        }

        if let n = result {
            Section("Result") {
                LabeledContent("Food", value: n.foodName)
                LabeledContent("Per 100 g", value: "\(Int(n.kcalPer100g)) kcal")
                LabeledContent("Source", value: n.source.rawValue)
            }

            Section("Portion") {
                Stepper("\(Int(portionGrams)) g", value: $portionGrams, in: 10...1000, step: 10)
                LabeledContent("Calories", value: "\(Int(n.kcal(for: portionGrams))) kcal")
            }

            Section {
                Button("Add to \(selectedMeal.rawValue)") { save(n) }
                    .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                    .fontWeight(.semibold)
            }
        }
    }

    private var customSections: some View {
        Group {
            Section("Food") {
                TextField("Food name", text: $customName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                Stepper("\(Int(customPortionGrams)) g portion", value: $customPortionGrams, in: 1...5000, step: 10)
            }

            Section("Calories") {
                nutrientField("Calories", value: $customKcal, unit: "kcal")
            }

            Section("Nutrition Details") {
                nutrientField("Protein", value: $customProtein, unit: "g")
                nutrientField("Carbs", value: $customCarbs, unit: "g")
                nutrientField("Sugar", value: $customSugar, unit: "g")
                nutrientField("Fat", value: $customFat, unit: "g")
                nutrientField("Saturated fat", value: $customSaturatedFat, unit: "g")
                nutrientField("Fiber", value: $customFiber, unit: "g")
                nutrientField("Sodium", value: $customSodium, unit: "mg")
            }

            Section {
                Button("Add to \(selectedMeal.rawValue)") { saveCustomFood() }
                    .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                    .fontWeight(.semibold)
                    .disabled(!customFoodIsValid)
            } footer: {
                Text("Enter values for the portion you are logging, not per 100 g.")
            }
        }
    }

    private var customFoodIsValid: Bool {
        !customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        customPortionGrams > 0 &&
        customKcal >= 0
    }

    private func nutrientField(_ title: String, value: Binding<Double>, unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(unit, value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(unit)
                .foregroundColor(.secondary)
        }
    }

    private func search() {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isSearching = true
        errorMessage = nil
        result = nil
        Task {
            do {
                result = try await NutritionService.shared.fetchNutrition(for: query)
            } catch {
                errorMessage = error.localizedDescription
            }
            isSearching = false
        }
    }

    private func save(_ n: NutritionData) {
        let entry = FoodEntry(
            date: Calendar.current.startOfDay(for: Date()),
            meal: selectedMeal,
            foodName: n.foodName,
            portionGrams: portionGrams,
            kcal: n.kcal(for: portionGrams),
            protein: n.protein(for: portionGrams),
            carbs: n.carbs(for: portionGrams),
            sugar: n.sugar(for: portionGrams),
            fat: n.fat(for: portionGrams),
            saturatedFat: n.saturatedFat(for: portionGrams),
            fiber: n.fiber(for: portionGrams),
            sodium: n.sodium(for: portionGrams) ?? 0,
            nutriScore: n.nutriScore,
            source: n.source
        )
        let repo = FoodLogRepository(context: modelContext)
        try? repo.insert(entry)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        NotificationCenter.default.post(name: .foodEntryDidChange, object: nil)
        dismiss()
    }

    private func saveCustomFood() {
        guard customFoodIsValid else {
            errorMessage = "Enter at least a food name and valid portion."
            return
        }

        let entry = FoodEntry(
            date: Calendar.current.startOfDay(for: Date()),
            meal: selectedMeal,
            foodName: customName.trimmingCharacters(in: .whitespacesAndNewlines),
            portionGrams: customPortionGrams,
            kcal: customKcal,
            protein: customProtein,
            carbs: customCarbs,
            sugar: customSugar,
            fat: customFat,
            saturatedFat: customSaturatedFat,
            fiber: customFiber,
            sodium: customSodium,
            source: .manual
        )
        let repo = FoodLogRepository(context: modelContext)
        try? repo.insert(entry)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        NotificationCenter.default.post(name: .foodEntryDidChange, object: nil)
        dismiss()
    }
}
