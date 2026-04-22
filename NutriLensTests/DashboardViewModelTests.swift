import XCTest
import SwiftUI
@testable import NutriLens

final class DashboardViewModelTests: XCTestCase {

    @MainActor
    func test_totalKcal_sumEntries() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.entries = FoodEntry.mockEntries()
        let expectedKcal = vm.entries.reduce(0) { $0 + $1.kcal }
        XCTAssertEqual(vm.totalKcal, expectedKcal, accuracy: 0.01)
    }

    @MainActor
    func test_budgetDelta_underBudget() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.entries = [
            FoodEntry(date: Date(), meal: .lunch, foodName: "Test", portionGrams: 100,
                      kcal: 500, protein: 20, carbs: 60, sugar: 5, fat: 10,
                      saturatedFat: 2, fiber: 3, sodium: 100, source: .mock)
        ]
        XCTAssertEqual(vm.budgetDelta, 1500, accuracy: 0.01)
        XCTAssertFalse(vm.isOverBudget)
    }

    @MainActor
    func test_budgetDelta_overBudget() {
        let vm = DashboardViewModel(dailyBudget: 1000)
        vm.entries = [
            FoodEntry(date: Date(), meal: .dinner, foodName: "Test", portionGrams: 100,
                      kcal: 1500, protein: 50, carbs: 150, sugar: 10, fat: 60,
                      saturatedFat: 20, fiber: 5, sodium: 300, source: .mock)
        ]
        XCTAssertEqual(vm.budgetDelta, -500, accuracy: 0.01)
        XCTAssertTrue(vm.isOverBudget)
    }

    @MainActor
    func test_budgetProgress_clampedAt120Percent() {
        let vm = DashboardViewModel(dailyBudget: 1000)
        vm.entries = [
            FoodEntry(date: Date(), meal: .dinner, foodName: "Test", portionGrams: 100,
                      kcal: 5000, protein: 100, carbs: 500, sugar: 50, fat: 200,
                      saturatedFat: 80, fiber: 10, sodium: 500, source: .mock)
        ]
        XCTAssertEqual(vm.budgetProgress, 1.2, accuracy: 0.001)
    }

    @MainActor
    func test_entriesGroupedByMeal() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.entries = FoodEntry.mockEntries()

        let breakfastCount = vm.entries(for: .breakfast).count
        let lunchCount = vm.entries(for: .lunch).count
        let snackCount = vm.entries(for: .snack).count
        let dinnerCount = vm.entries(for: .dinner).count

        XCTAssertEqual(breakfastCount, 2)
        XCTAssertEqual(lunchCount, 2)
        XCTAssertEqual(snackCount, 1)
        XCTAssertEqual(dinnerCount, 1)
    }

    @MainActor
    func test_macroTotals() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.entries = FoodEntry.mockEntries()
        let expectedProtein = vm.entries.reduce(0) { $0 + $1.protein }
        XCTAssertEqual(vm.totalProtein, expectedProtein, accuracy: 0.01)
    }

    @MainActor
    func test_dateNavigation_goToPreviousDay() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        let today = Calendar.current.startOfDay(for: Date())
        vm.selectedDate = today
        vm.goToPreviousDay()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        XCTAssertEqual(vm.selectedDate, yesterday)
    }

    @MainActor
    func test_dateNavigation_cannotGoBeyondToday() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        let today = Calendar.current.startOfDay(for: Date())
        vm.selectedDate = today
        XCTAssertFalse(vm.canGoToNextDay)
    }

    @MainActor
    func test_ringColor_green_under75Percent() {
        let vm = DashboardViewModel(dailyBudget: 2000)
        vm.entries = [
            FoodEntry(date: Date(), meal: .breakfast, foodName: "Test", portionGrams: 100,
                      kcal: 1000, protein: 0, carbs: 0, sugar: 0, fat: 0,
                      saturatedFat: 0, fiber: 0, sodium: 0, source: .mock)
        ]
        // 1000/2000 = 50% → green
        XCTAssertEqual(vm.ringColor, Color(red: 0.18, green: 0.80, blue: 0.44))
    }
}
