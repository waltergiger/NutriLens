import SwiftUI

struct MealLoggerSheet: View {
    let nutrition: NutritionData
    let capturedImage: UIImage?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @StateObject private var vm = MealLogViewModel()
    @State private var showSuccessToast = false
    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Meal type selector
                    mealSelector

                    // Date selector
                    dateSelector

                    // Portion summary
                    portionSection

                    // Confirm button
                    confirmButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 40)
            }
            .navigationTitle("Log this Meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .overlay(alignment: .top) {
                if showSuccessToast {
                    successToast
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            vm.nutrition = nutrition
            vm.capturedImage = capturedImage
            vm.portionGrams = 100
        }
    }

    // MARK: - Meal Selector

    private var mealSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Meal")
                .font(.headline)

            HStack(spacing: 10) {
                ForEach(Meal.allCases) { meal in
                    MealTile(meal: meal, isSelected: vm.selectedMeal == meal) {
                        vm.selectedMeal = meal
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                }
            }
        }
    }

    // MARK: - Date Selector

    private var dateSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Date")
                .font(.headline)

            DatePicker(
                "Log date",
                selection: $vm.selectedDate,
                in: vm.minDate...vm.maxDate,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
    }

    // MARK: - Portion Section

    private var portionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Portion")
                .font(.headline)

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Int(vm.portionGrams)) g")
                        .font(.title3.bold())
                    Text("portion size")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(vm.kcalForPortion)) kcal")
                        .font(.title3.bold())
                        .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                    Text("calories")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Slider(value: $vm.portionGrams, in: 10...1000, step: 5)
                .tint(Color(red: 0.18, green: 0.80, blue: 0.44))
        }
    }

    // MARK: - Confirm Button

    private var confirmButton: some View {
        Button {
            let repo = FoodLogRepository(context: modelContext)
            vm.save(using: repo)
        } label: {
            Group {
                if vm.isSaving {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("Add to \(vm.selectedMeal.icon) \(vm.selectedMeal.rawValue)")
                        .font(.headline)
                        .foregroundColor(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(red: 0.18, green: 0.80, blue: 0.44))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(vm.isSaving)
        .onChange(of: vm.savedSuccessfully) { _, success in
            guard success else { return }
            withAnimation(.spring()) {
                showSuccessToast = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                withAnimation { showSuccessToast = false }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    dismiss()
                }
            }
        }
        .alert("Error", isPresented: .constant(vm.errorMessage != nil)) {
            Button("OK") { vm.errorMessage = nil }
        } message: {
            Text(vm.errorMessage ?? "")
        }
    }

    // MARK: - Toast

    private var successToast: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
            Text("Added to \(vm.selectedMeal.rawValue) ✓")
                .font(.subheadline.bold())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .shadow(radius: 6)
        .padding(.top, 8)
    }
}

// MARK: - Meal Tile

private struct MealTile: View {
    let meal: Meal
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Text(meal.icon)
                    .font(.title2)
                Text(meal.rawValue)
                    .font(.caption.bold())
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? meal.color : Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? meal.color : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}
