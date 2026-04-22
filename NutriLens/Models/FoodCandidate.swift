import Foundation

/// A food item identified by the AI recognition pipeline, before nutritional data is fetched.
struct FoodCandidate: Identifiable, Equatable {
    let id: UUID
    let name: String
    let confidence: Double  // 0.0 – 1.0

    var confidencePercent: Int { Int(confidence * 100) }

    init(id: UUID = UUID(), name: String, confidence: Double) {
        self.id = id
        self.name = name
        self.confidence = confidence
    }
}

// MARK: - Mock candidates for previews
extension FoodCandidate {
    static let mockCandidates: [FoodCandidate] = [
        FoodCandidate(name: "Apple", confidence: 0.94),
        FoodCandidate(name: "Red Apple", confidence: 0.81),
        FoodCandidate(name: "Fruit", confidence: 0.60),
    ]
}
