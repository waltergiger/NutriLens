import Foundation
import SwiftUI

enum Meal: String, CaseIterable, Codable, Identifiable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .breakfast: return "🌅"
        case .lunch: return "☀️"
        case .dinner: return "🌙"
        case .snack: return "🍎"
        }
    }

    var color: Color {
        switch self {
        case .breakfast: return Color(red: 1.0, green: 0.65, blue: 0.0)
        case .lunch: return Color(red: 0.18, green: 0.80, blue: 0.44)
        case .dinner: return Color(red: 0.36, green: 0.36, blue: 0.84)
        case .snack: return Color(red: 0.91, green: 0.30, blue: 0.24)
        }
    }

    /// Auto-suggest current meal based on time of day
    static var suggested: Meal {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<11: return .breakfast
        case 11..<15: return .lunch
        case 15..<18: return .snack
        default: return .dinner
        }
    }
}
