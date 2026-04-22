import Foundation
import SwiftUI

enum ActivityLevel: String, CaseIterable, Identifiable {
    case sedentary = "Sedentary"
    case light = "Light"
    case moderate = "Moderate"
    case active = "Active"
    case veryActive = "Very Active"

    var id: String { rawValue }

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        case .veryActive: return 1.9
        }
    }
}

enum BiologicalSex: String, CaseIterable, Identifiable {
    case male = "Male"
    case female = "Female"
    var id: String { rawValue }
}

enum Units: String, CaseIterable, Identifiable {
    case metric = "Metric (g, ml)"
    case imperial = "Imperial (oz, fl oz)"
    var id: String { rawValue }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    // MARK: - Calorie & Macro Goals (persisted via AppStorage)

    @AppStorage("dailyCalorieBudget") var dailyCalorieBudget: Double = 2000
    @AppStorage("proteinTargetG") var proteinTargetG: Double = 150
    @AppStorage("carbsTargetG") var carbsTargetG: Double = 250
    @AppStorage("fatTargetG") var fatTargetG: Double = 65

    // MARK: - Profile

    @AppStorage("profileAge") var age: Int = 30
    @AppStorage("profileSex") var sexRaw: String = BiologicalSex.male.rawValue
    @AppStorage("profileWeightKg") var weightKg: Double = 70
    @AppStorage("profileHeightCm") var heightCm: Double = 175
    @AppStorage("profileActivity") var activityRaw: String = ActivityLevel.moderate.rawValue

    var sex: BiologicalSex {
        get { BiologicalSex(rawValue: sexRaw) ?? .male }
        set { sexRaw = newValue.rawValue }
    }

    var activityLevel: ActivityLevel {
        get { ActivityLevel(rawValue: activityRaw) ?? .moderate }
        set { activityRaw = newValue.rawValue }
    }

    // MARK: - App Preferences

    @AppStorage("defaultMeal") var defaultMealRaw: String = ""  // empty = auto-suggest
    @AppStorage("units") var unitsRaw: String = Units.metric.rawValue
    @AppStorage("colorScheme") var colorSchemeRaw: String = "system"
    @AppStorage("hapticsEnabled") var hapticsEnabled: Bool = true

    var preferredUnits: Units {
        get { Units(rawValue: unitsRaw) ?? .metric }
        set { unitsRaw = newValue.rawValue }
    }

    // MARK: - TDEE calculation (Mifflin-St Jeor)

    /// Macro split kcal equivalent (for helper text)
    var macroSplitKcal: Double {
        proteinTargetG * 4 + carbsTargetG * 4 + fatTargetG * 9
    }

    func calculateTDEE() {
        // Mifflin-St Jeor BMR
        let bmr: Double
        if sex == .male {
            bmr = 10 * weightKg + 6.25 * heightCm - 5 * Double(age) + 5
        } else {
            bmr = 10 * weightKg + 6.25 * heightCm - 5 * Double(age) - 161
        }
        let tdee = bmr * activityLevel.multiplier
        dailyCalorieBudget = tdee.rounded()
    }

    // MARK: - Validation

    var calorieBudgetIsValid: Bool {
        dailyCalorieBudget >= 800 && dailyCalorieBudget <= 9999
    }

    var colorScheme: ColorScheme? {
        switch colorSchemeRaw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
