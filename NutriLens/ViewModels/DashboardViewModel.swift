import Foundation
import SwiftUI
import SwiftData
import HealthKit

@MainActor
final class DashboardViewModel: ObservableObject {
    // MARK: - Published state

    @Published var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @Published var entries: [FoodEntry] = []
    @Published var daysWithData: Set<Date> = []

    // Budget comes from @AppStorage; injected on init
    var dailyBudget: Double

    // MARK: - HealthKit burned calories

    @Published var burnedKcal: Double = 0
    @Published var stepCount: Double = 0
    @Published var exerciseMinutes: Double = 0
    @Published var isSyncingHealth: Bool = false
    @Published var lastHealthKitSync: Date? = {
        let t = UserDefaults.standard.double(forKey: "lastHealthKitSync")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }()
    @Published var isHealthKitAvailable: Bool = HKHealthStore.isHealthDataAvailable()

    /// Daily budget adjusted for calories burned today.
    var effectiveBudget: Double { dailyBudget + burnedKcal }

    // MARK: - Derived totals

    var totalKcal: Double { entries.reduce(0) { $0 + $1.kcal } }
    var totalProtein: Double { entries.reduce(0) { $0 + $1.protein } }
    var totalCarbs: Double { entries.reduce(0) { $0 + $1.carbs } }
    var totalFat: Double { entries.reduce(0) { $0 + $1.fat } }

    var budgetDelta: Double { effectiveBudget - totalKcal }
    var isOverBudget: Bool { budgetDelta < 0 }

    /// 0.0 – 1.0 (capped at ~1.2 to show overflow visually)
    var budgetProgress: Double {
        guard effectiveBudget > 0 else { return 0 }
        return min(totalKcal / effectiveBudget, 1.2)
    }

    var ringColor: Color {
        let ratio = effectiveBudget > 0 ? totalKcal / effectiveBudget : 0
        switch ratio {
        case ..<0.75: return Color(red: 0.18, green: 0.80, blue: 0.44)
        case 0.75..<0.90: return Color(red: 1.0, green: 0.76, blue: 0.03)
        case 0.90..<1.0: return Color(red: 1.0, green: 0.45, blue: 0.0)
        default: return Color(red: 0.91, green: 0.30, blue: 0.24)
        }
    }

    // MARK: - Per-meal grouping

    func entries(for meal: Meal) -> [FoodEntry] {
        entries.filter { $0.mealType == meal }
    }

    func kcal(for meal: Meal) -> Double {
        entries(for: meal).reduce(0) { $0 + $1.kcal }
    }

    // MARK: - Calendar dot status

    enum DayStatus { case underBudget, overBudget, noData }

    func status(for day: Date) -> DayStatus {
        guard daysWithData.contains(day) else { return .noData }
        // We can't compute per-day totals cheaply here without the repo;
        // the dot is set when loadEntries is called for each day.
        return .underBudget  // simplified; real impl would cache per-day totals
    }

    // MARK: - Date navigation

    func goToPreviousDay() {
        selectedDate = Calendar.current.date(byAdding: .day, value: -1, to: selectedDate)!
    }

    func goToNextDay() {
        let next = Calendar.current.date(byAdding: .day, value: 1, to: selectedDate)!
        let today = Calendar.current.startOfDay(for: Date())
        selectedDate = min(next, today)
    }

    var canGoToNextDay: Bool {
        let today = Calendar.current.startOfDay(for: Date())
        return selectedDate < today
    }

    // MARK: - Load

    init(dailyBudget: Double = 2000) {
        self.dailyBudget = dailyBudget
    }

    func loadEntries(from repository: FoodLogRepository) {
        do {
            entries = try repository.entries(for: selectedDate)
            daysWithData = try repository.daysWithEntries()
        } catch {
            entries = []
        }
    }

    // MARK: - Delete

    func delete(_ entry: FoodEntry, from repository: FoodLogRepository) {
        do {
            try repository.delete(entry)
            loadEntries(from: repository)
            if isOverBudget { triggerOverBudgetHaptic() }
        } catch {}
    }

    // MARK: - HealthKit sync

    func syncHealthData() {
        guard !isSyncingHealth else { return }   // prevent concurrent syncs
        // Reset immediately so stale data from a previous date isn't shown
        burnedKcal = 0
        stepCount = 0
        exerciseMinutes = 0
        guard isHealthKitAvailable else { return }
        isSyncingHealth = true
        Task {
            do {
                try await HealthKitService.shared.requestAuthorization()
                let snapshot = try await HealthKitService.shared.fetchSnapshot(for: selectedDate)
                burnedKcal = snapshot.activeKcal
                stepCount = snapshot.stepCount
                exerciseMinutes = snapshot.exerciseMinutes
                let now = Date()
                lastHealthKitSync = now
                UserDefaults.standard.set(now.timeIntervalSince1970, forKey: "lastHealthKitSync")
            } catch {
                // HealthKit is optional — silent failure is fine
            }
            isSyncingHealth = false
        }
    }

    // MARK: - Haptics

    func triggerOverBudgetHaptic() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
    }
}
