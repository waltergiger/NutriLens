import SwiftUI
import Charts

struct ResultsView: View {
    let capturedImage: UIImage

    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = ResultsViewModel()
    @State private var showMealLogger = false
    @State private var showAlternatives = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    // Header photo
                    Image(uiImage: capturedImage)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 220)
                        .clipped()

                    if vm.isLoading {
                        loadingView
                    } else if let nutrition = vm.nutrition {
                        nutritionContent(nutrition)
                    } else if let error = vm.errorMessage {
                        errorView(error)
                    }
                }
            }
            .ignoresSafeArea(edges: .top)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showMealLogger) {
                if let nutrition = vm.nutrition {
                    MealLoggerSheet(nutrition: nutrition, capturedImage: capturedImage)
                }
            }
            .confirmationDialog("Alternative Foods", isPresented: $showAlternatives, titleVisibility: .visible) {
                ForEach(vm.candidates.dropFirst()) { candidate in
                    Button(candidate.name) {
                        Task { await vm.selectCandidate(candidate) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.medium, .large])
        .task { await vm.analyze(image: capturedImage) }
    }

    // MARK: - Sub-views

    private var loadingView: some View {
        VStack(spacing: 20) {
            // Animated scanning line
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray6))
                    .frame(height: 4)
                ScanningLineView()
            }
            .padding(.horizontal)
            .padding(.top, 24)

            Text("Identifying food…")
                .font(.headline)
                .foregroundColor(.secondary)
            ProgressView()
        }
        .padding(.top, 40)
    }

    private func nutritionContent(_ n: NutritionData) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            // Food name + NutriScore
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(n.foodName)
                        .font(.title2.bold())
                    Text("Source: \(n.source.rawValue)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if let score = n.nutriScore {
                    NutriScoreBadge(grade: score)
                }
            }

            // Portion slider
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Portion")
                        .font(.subheadline.bold())
                    Spacer()
                    Text("\(Int(vm.portionGrams)) g  •  \(Int(n.kcal(for: vm.portionGrams))) kcal")
                        .font(.subheadline)
                        .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                        .fontWeight(.semibold)
                }
                Slider(value: $vm.portionGrams, in: 10...1000, step: 5)
                    .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
            }

            Divider()

            // Macro donut chart
            MacroDonutChart(nutrition: n, portionGrams: vm.portionGrams)
                .frame(height: 220)

            Divider()

            // Micronutrients
            MicronutrientList(nutrition: n, portionGrams: vm.portionGrams)

            // Correction + Log buttons
            VStack(spacing: 12) {
                if vm.candidates.count > 1 {
                    Button {
                        showAlternatives = true
                    } label: {
                        Label("Not this food?", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Button {
                    showMealLogger = true
                } label: {
                    Label("Log this meal", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 0.18, green: 0.80, blue: 0.44))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 44))
                .foregroundColor(.orange)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Button("Try Again") { Task { await vm.analyze(image: capturedImage) } }
                .buttonStyle(.bordered)
        }
        .padding(.top, 40)
        .padding(.horizontal)
    }
}

// MARK: - ResultsViewModel (local to this screen)

@MainActor
private final class ResultsViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var candidates: [FoodCandidate] = []
    @Published var nutrition: NutritionData?
    @Published var portionGrams: Double = 100
    @Published var errorMessage: String?

    func analyze(image: UIImage) async {
        isLoading = true
        errorMessage = nil
        do {
            candidates = try await FoodRecognitionService.shared.recognizeFood(in: image)
            nutrition = try await fetchNutritionForBestCandidate()
            if nutrition == nil {
                errorMessage = "Could not identify the food. Try again."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func fetchNutritionForBestCandidate() async throws -> NutritionData? {
        for candidate in candidates {
            if let nutrition = try? await NutritionService.shared.fetchNutrition(for: candidate.name) {
                return nutrition
            }
        }
        return nil
    }

    func selectCandidate(_ candidate: FoodCandidate) async {
        isLoading = true
        errorMessage = nil
        do {
            nutrition = try await NutritionService.shared.fetchNutrition(for: candidate.name)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

// MARK: - Supporting views

struct ScanningLineView: View {
    @State private var offset: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(Color(red: 0.18, green: 0.80, blue: 0.44).opacity(0.7))
                .frame(height: 3)
                .offset(y: offset)
                .onAppear {
                    withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: true)) {
                        offset = geo.size.height - 3
                    }
                }
        }
    }
}

struct NutriScoreBadge: View {
    let grade: String

    private var color: Color {
        switch grade {
        case "A": return Color(red: 0.0, green: 0.56, blue: 0.22)
        case "B": return Color(red: 0.51, green: 0.73, blue: 0.25)
        case "C": return Color(red: 0.98, green: 0.76, blue: 0.0)
        case "D": return Color(red: 0.98, green: 0.50, blue: 0.10)
        default:  return Color(red: 0.89, green: 0.19, blue: 0.19)
        }
    }

    var body: some View {
        VStack(spacing: 1) {
            Text("Nutri-Score")
                .font(.system(size: 9, weight: .semibold))
            Text(grade)
                .font(.system(size: 22, weight: .black))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct MacroDonutChart: View {
    let nutrition: NutritionData
    let portionGrams: Double

    private var protein: Double { nutrition.protein(for: portionGrams) }
    private var carbs: Double { nutrition.carbs(for: portionGrams) }
    private var fat: Double { nutrition.fat(for: portionGrams) }

    var body: some View {
        HStack(spacing: 24) {
            Chart {
                SectorMark(angle: .value("Protein", protein * 4), innerRadius: .ratio(0.58), angularInset: 2)
                    .foregroundStyle(Color(red: 0.35, green: 0.55, blue: 0.96))
                    .cornerRadius(4)
                SectorMark(angle: .value("Carbs", carbs * 4), innerRadius: .ratio(0.58), angularInset: 2)
                    .foregroundStyle(Color(red: 0.98, green: 0.76, blue: 0.0))
                    .cornerRadius(4)
                SectorMark(angle: .value("Fat", fat * 9), innerRadius: .ratio(0.58), angularInset: 2)
                    .foregroundStyle(Color(red: 0.91, green: 0.30, blue: 0.24))
                    .cornerRadius(4)
            }
            .frame(width: 140, height: 140)
            .overlay {
                VStack(spacing: 0) {
                    Text("\(Int(nutrition.kcal(for: portionGrams)))")
                        .font(.title3.bold())
                    Text("kcal")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                MacroLegendRow(label: "Protein", value: protein, unit: "g",
                               color: Color(red: 0.35, green: 0.55, blue: 0.96))
                MacroLegendRow(label: "Carbs", value: carbs, unit: "g",
                               color: Color(red: 0.98, green: 0.76, blue: 0.0))
                MacroLegendRow(label: "Fat", value: fat, unit: "g",
                               color: Color(red: 0.91, green: 0.30, blue: 0.24))
                MacroLegendRow(label: "Fiber", value: nutrition.fiber(for: portionGrams), unit: "g",
                               color: Color(red: 0.18, green: 0.80, blue: 0.44))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct MacroLegendRow: View {
    let label: String
    let value: Double
    let unit: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(label).font(.subheadline).foregroundColor(.secondary)
            Spacer()
            Text(String(format: "%.1f \(unit)", value)).font(.subheadline.bold())
        }
    }
}

struct MicronutrientList: View {
    let nutrition: NutritionData
    let portionGrams: Double

    // Daily reference values (EU/FDA general)
    private let dvSodium: Double = 2300
    private let dvPotassium: Double = 4700
    private let dvCalcium: Double = 1300
    private let dvIron: Double = 18
    private let dvVitaminA: Double = 900
    private let dvVitaminC: Double = 90
    private let dvVitaminD: Double = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Micronutrients")
                .font(.headline)
                .padding(.bottom, 4)

            if let v = nutrition.sodium(for: portionGrams) {
                MicroRow(name: "Sodium", value: v, unit: "mg", dv: dvSodium)
            }
            if let v = nutrition.potassium(for: portionGrams) {
                MicroRow(name: "Potassium", value: v, unit: "mg", dv: dvPotassium)
            }
            if let v = nutrition.calcium(for: portionGrams) {
                MicroRow(name: "Calcium", value: v, unit: "mg", dv: dvCalcium)
            }
            if let v = nutrition.iron(for: portionGrams) {
                MicroRow(name: "Iron", value: v, unit: "mg", dv: dvIron)
            }
            if let v = nutrition.vitaminA(for: portionGrams) {
                MicroRow(name: "Vitamin A", value: v, unit: "µg", dv: dvVitaminA)
            }
            if let v = nutrition.vitaminC(for: portionGrams) {
                MicroRow(name: "Vitamin C", value: v, unit: "mg", dv: dvVitaminC)
            }
            if let v = nutrition.vitaminD(for: portionGrams) {
                MicroRow(name: "Vitamin D", value: v, unit: "µg", dv: dvVitaminD)
            }
        }
    }
}

struct MicroRow: View {
    let name: String
    let value: Double
    let unit: String
    let dv: Double

    private var percentage: Int { Int((value / dv) * 100) }
    private var progress: Double { min(value / dv, 1.0) }

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(name).font(.subheadline)
                Spacer()
                Text(String(format: "%.1f \(unit)  ·  \(percentage)% DV", value))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            ProgressView(value: progress)
                .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
        .padding(.vertical, 4)
    }
}
