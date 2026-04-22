import XCTest
@testable import NutriLens

/// Tests for the HealthKit-related logic in DashboardViewModel.
/// HealthKit itself cannot run on a simulator, so these tests validate the
/// ViewModel's state management: correct reset, guard conditions, and
/// effective-budget arithmetic.
@MainActor
final class HealthKitIntegrationTests: XCTestCase {

    // MARK: - effectiveBudget

    func test_effectiveBudget_equals_budget_when_no_burned() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        XCTAssertEqual(vm.effectiveBudget, 2000, accuracy: 0.01)
    }

    func test_effectiveBudget_adds_burnedKcal() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 450
        XCTAssertEqual(vm.effectiveBudget, 2450, accuracy: 0.01)
    }

    func test_budgetDelta_uses_effectiveBudget() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 300
        vm.entries = [
            FoodEntry(date: Date(), meal: .lunch, foodName: "Test", portionGrams: 100,
                      kcal: 1800, protein: 0, carbs: 0, sugar: 0, fat: 0,
                      saturatedFat: 0, fiber: 0, sodium: 0, source: .mock)
        ]
        // effectiveBudget = 2300, consumed = 1800 → delta = 500
        XCTAssertEqual(vm.budgetDelta, 500, accuracy: 0.01)
        XCTAssertFalse(vm.isOverBudget)
    }

    func test_isOverBudget_with_burned_calories() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 200   // effective = 2200
        vm.entries = [
            FoodEntry(date: Date(), meal: .dinner, foodName: "Test", portionGrams: 100,
                      kcal: 2300, protein: 0, carbs: 0, sugar: 0, fat: 0,
                      saturatedFat: 0, fiber: 0, sodium: 0, source: .mock)
        ]
        // 2300 consumed > 2200 effective → over budget
        XCTAssertTrue(vm.isOverBudget)
    }

    // MARK: - syncHealthData guard: unavailable device

    func test_syncHealthData_noOp_when_unavailable() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 500
        vm.isHealthKitAvailable = false

        vm.syncHealthData()

        // burnedKcal is reset to 0 and no sync runs
        XCTAssertEqual(vm.burnedKcal, 0)
        XCTAssertFalse(vm.isSyncingHealth)
    }

    func test_syncHealthData_resets_burnedKcal_immediately() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 800
        vm.isHealthKitAvailable = false   // will bail out after reset

        vm.syncHealthData()

        XCTAssertEqual(vm.burnedKcal, 0, "Stale burned value must be cleared before async fetch")
    }

    // MARK: - isSyncingHealth prevents concurrent syncs

    func test_second_syncHealthData_call_ignored_while_syncing() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.isSyncingHealth = true   // simulate in-flight sync

        // This call should be a no-op (guard !isSyncingHealth)
        vm.burnedKcal = 99
        vm.syncHealthData()   // should return without resetting burnedKcal
        XCTAssertEqual(vm.burnedKcal, 99, "Concurrent sync should be skipped")
    }

    // MARK: - budgetProgress with burned calories

    func test_budgetProgress_uses_effectiveBudget() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.burnedKcal = 500   // effective = 2500
        vm.entries = [
            FoodEntry(date: Date(), meal: .lunch, foodName: "Test", portionGrams: 100,
                      kcal: 1250, protein: 0, carbs: 0, sugar: 0, fat: 0,
                      saturatedFat: 0, fiber: 0, sodium: 0, source: .mock)
        ]
        // 1250 / 2500 = 0.5
        XCTAssertEqual(vm.budgetProgress, 0.5, accuracy: 0.001)
    }
}
