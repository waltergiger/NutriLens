import XCTest
import SwiftData
@testable import NutriLens

@MainActor
final class FoodLogRepositoryTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: FoodLogRepository!

    override func setUpWithError() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: FoodEntry.self, configurations: config)
        repository = FoodLogRepository(context: container.mainContext)
    }

    override func tearDownWithError() throws {
        container = nil
        repository = nil
    }

    // MARK: - Insert & Read

    func test_insert_and_read_entry() throws {
        let entry = makeEntry(meal: .lunch, kcal: 300)
        try repository.insert(entry)

        let fetched = try repository.entries(for: Date())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.kcal, 300)
    }

    func test_entries_filtered_by_date() throws {
        let today = Calendar.current.startOfDay(for: Date())
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!

        let todayEntry = makeEntry(date: today, meal: .breakfast, kcal: 200)
        let yesterdayEntry = makeEntry(date: yesterday, meal: .dinner, kcal: 500)

        try repository.insert(todayEntry)
        try repository.insert(yesterdayEntry)

        let todayFetched = try repository.entries(for: today)
        let yesterdayFetched = try repository.entries(for: yesterday)

        XCTAssertEqual(todayFetched.count, 1)
        XCTAssertEqual(todayFetched.first?.kcal, 200)
        XCTAssertEqual(yesterdayFetched.count, 1)
        XCTAssertEqual(yesterdayFetched.first?.kcal, 500)
    }

    // MARK: - Daily Totals

    func test_dailyTotals_sums_all_entries() throws {
        try repository.insert(makeEntry(meal: .breakfast, kcal: 300, protein: 10))
        try repository.insert(makeEntry(meal: .lunch, kcal: 600, protein: 40))
        try repository.insert(makeEntry(meal: .dinner, kcal: 500, protein: 35))

        let totals = try repository.dailyTotals(for: Date())
        XCTAssertEqual(totals.kcal, 1400, accuracy: 0.01)
        XCTAssertEqual(totals.protein, 85, accuracy: 0.01)
    }

    func test_dailyTotals_zero_when_no_entries() throws {
        let totals = try repository.dailyTotals(for: Date())
        XCTAssertEqual(totals.kcal, 0)
        XCTAssertEqual(totals.protein, 0)
    }

    // MARK: - Delete

    func test_delete_entry() throws {
        let entry = makeEntry(meal: .snack, kcal: 100)
        try repository.insert(entry)
        XCTAssertEqual(try repository.entries(for: Date()).count, 1)

        try repository.delete(entry)
        XCTAssertEqual(try repository.entries(for: Date()).count, 0)
    }

    func test_deleteAll_in_range() throws {
        let today = Calendar.current.startOfDay(for: Date())
        try repository.insert(makeEntry(date: today, meal: .breakfast, kcal: 200))
        try repository.insert(makeEntry(date: today, meal: .lunch, kcal: 400))
        XCTAssertEqual(try repository.entries(for: today).count, 2)

        try repository.deleteAll(in: today...today)
        XCTAssertEqual(try repository.entries(for: today).count, 0)
    }

    // MARK: - Update

    func test_update_changes_kcal_and_portion() throws {
        let entry = makeEntry(meal: .lunch, kcal: 100)
        try repository.insert(entry)

        let newNutrition = NutritionData.mockPasta
        try repository.update(entry, portionGrams: 200, nutrition: newNutrition)

        let fetched = try repository.entries(for: Date()).first!
        XCTAssertEqual(fetched.portionGrams, 200)
        XCTAssertEqual(fetched.kcal, newNutrition.kcal(for: 200), accuracy: 0.01)
    }

    // MARK: - CSV Export

    func test_csv_export_contains_header() throws {
        try repository.insert(makeEntry(meal: .breakfast, kcal: 300))
        let csv = try repository.exportCSV()
        XCTAssertTrue(csv.hasPrefix("Date,Meal,Food"))
    }

    func test_csv_export_contains_entry() throws {
        let entry = makeEntry(meal: .lunch, kcal: 450)
        entry.foodName = "Test Banana"
        try repository.insert(entry)
        let csv = try repository.exportCSV()
        XCTAssertTrue(csv.contains("Test Banana"))
        XCTAssertTrue(csv.contains("Lunch"))
    }

    // MARK: - daysWithEntries

    func test_daysWithEntries_returns_distinct_days() throws {
        let today = Calendar.current.startOfDay(for: Date())
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        try repository.insert(makeEntry(date: today, meal: .breakfast, kcal: 100))
        try repository.insert(makeEntry(date: today, meal: .lunch, kcal: 200))
        try repository.insert(makeEntry(date: yesterday, meal: .dinner, kcal: 300))

        let days = try repository.daysWithEntries()
        XCTAssertEqual(days.count, 2)
        XCTAssertTrue(days.contains(today))
        XCTAssertTrue(days.contains(yesterday))
    }

    // MARK: - Helpers

    private func makeEntry(
        date: Date = Date(),
        meal: Meal = .lunch,
        kcal: Double = 300,
        protein: Double = 20
    ) -> FoodEntry {
        FoodEntry(
            date: Calendar.current.startOfDay(for: date),
            meal: meal,
            foodName: "Test Food",
            portionGrams: 100,
            kcal: kcal,
            protein: protein,
            carbs: 40,
            sugar: 5,
            fat: 8,
            saturatedFat: 2,
            fiber: 3,
            sodium: 50,
            source: .mock
        )
    }
}
