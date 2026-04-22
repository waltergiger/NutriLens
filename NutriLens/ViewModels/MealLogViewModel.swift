import Foundation
import SwiftUI
import UIKit

@MainActor
final class MealLogViewModel: ObservableObject {
    // MARK: - Published state

    @Published var selectedMeal: Meal = .suggested
    @Published var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @Published var portionGrams: Double = 100
    @Published var isSaving = false
    @Published var savedSuccessfully = false
    @Published var errorMessage: String?

    // Injected from ResultsView
    var nutrition: NutritionData?
    var capturedImage: UIImage?

    // Computed live kcal for the current portion
    var kcalForPortion: Double {
        nutrition?.kcal(for: portionGrams) ?? 0
    }

    // MARK: - Date constraint

    var minDate: Date {
        Calendar.current.date(byAdding: .day, value: -30, to: Date())!
    }
    var maxDate: Date { Calendar.current.startOfDay(for: Date()) }

    // MARK: - Actions

    func save(using repository: FoodLogRepository) {
        guard let n = nutrition else { return }
        isSaving = true
        errorMessage = nil

        let thumbnailData = capturedImage?
            .preparingThumbnail(of: CGSize(width: 120, height: 120))?
            .jpegData(compressionQuality: 0.6)

        let entry = FoodEntry(
            date: selectedDate,
            meal: selectedMeal,
            foodName: n.foodName,
            thumbnailData: thumbnailData,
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

        do {
            try repository.insert(entry)
            isSaving = false
            savedSuccessfully = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            NotificationCenter.default.post(name: .foodEntryDidChange, object: nil)
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
        }
    }

    func reset() {
        selectedMeal = .suggested
        selectedDate = Calendar.current.startOfDay(for: Date())
        portionGrams = 100
        savedSuccessfully = false
        errorMessage = nil
        nutrition = nil
        capturedImage = nil
    }
}
