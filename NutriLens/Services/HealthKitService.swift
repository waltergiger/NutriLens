import HealthKit
import Foundation

struct HealthSnapshot {
    var activeKcal: Double = 0
    var stepCount: Double  = 0
    var exerciseMinutes: Double = 0
}

actor HealthKitService {
    static let shared = HealthKitService()

    private let store = HKHealthStore()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    // MARK: - Authorization

    func requestAuthorization() async throws {
        guard isAvailable else { return }
        let types: Set<HKQuantityType> = [
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.stepCount),
            HKQuantityType(.appleExerciseTime),
        ]
        try await store.requestAuthorization(toShare: [], read: types)
    }

    // MARK: - Fetch

    /// Returns a full snapshot of health data for the given calendar day.
    func fetchSnapshot(for date: Date) async throws -> HealthSnapshot {
        guard isAvailable else { return HealthSnapshot() }
        async let kcal    = fetchSum(type: HKQuantityType(.activeEnergyBurned), date: date, unit: .kilocalorie())
        async let steps   = fetchSum(type: HKQuantityType(.stepCount),          date: date, unit: .count())
        async let minutes = fetchSum(type: HKQuantityType(.appleExerciseTime),  date: date, unit: .minute())
        return try await HealthSnapshot(activeKcal: kcal, stepCount: steps, exerciseMinutes: minutes)
    }

    /// Convenience — active energy burned only (used for budget math).
    func fetchEnergyBurned(for date: Date) async throws -> Double {
        guard isAvailable else { return 0 }
        return try await fetchSum(type: HKQuantityType(.activeEnergyBurned), date: date, unit: .kilocalorie())
    }

    // MARK: - Private

    private func fetchSum(type: HKQuantityType, date: Date, unit: HKUnit) async throws -> Double {
        let cal   = Calendar.current
        let start = cal.startOfDay(for: date)
        let end   = cal.date(byAdding: .day, value: 1, to: start)!
        let pred  = HKQuery.predicateForSamples(withStart: start, end: end,
                                                options: .strictStartDate)
        return try await withCheckedThrowingContinuation { cont in
            let q = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: pred,
                options: .cumulativeSum
            ) { _, stats, error in
                if let error { cont.resume(throwing: error); return }
                let value = stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
                cont.resume(returning: value)
            }
            store.execute(q)
        }
    }
}
