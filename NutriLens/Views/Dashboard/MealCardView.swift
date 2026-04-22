import SwiftUI

struct MealCardView: View {
    let meal: Meal
    let entries: [FoodEntry]
    let onDelete: (FoodEntry) -> Void
    let onAddManually: () -> Void

    @State private var isExpanded = true

    private var totalKcal: Double { entries.reduce(0) { $0 + $1.kcal } }

    var body: some View {
        VStack(spacing: 0) {
            // Header row — tap to expand/collapse
            Button {
                withAnimation(.spring(response: 0.3)) { isExpanded.toggle() }
            } label: {
                HStack {
                    // Meal icon + name
                    HStack(spacing: 8) {
                        Text(meal.icon)
                            .font(.title3)
                        Text(meal.rawValue)
                            .font(.headline)
                    }
                    Spacer()
                    // Stats
                    if !entries.isEmpty {
                        Text("\(entries.count) item\(entries.count == 1 ? "" : "s")  ·  \(Int(totalKcal)) kcal")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        Text("No entries")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .animation(.spring(response: 0.3), value: isExpanded)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)

            // Expanded content
            if isExpanded {
                Divider().padding(.horizontal, 16)

                if entries.isEmpty {
                    Text("Nothing logged yet")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                } else {
                    ForEach(entries) { entry in
                        FoodEntryRow(entry: entry, onDelete: { onDelete(entry) })
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                        Divider().padding(.leading, 16)
                    }
                }

                // Add manually button
                Button(action: onAddManually) {
                    Label("Add manually", systemImage: "plus")
                        .font(.subheadline)
                        .foregroundColor(Color(red: 0.18, green: 0.80, blue: 0.44))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 2)
    }
}

// MARK: - FoodEntryRow

private struct FoodEntryRow: View {
    let entry: FoodEntry
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let data = entry.thumbnailData, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray5))
                    .frame(width: 44, height: 44)
                    .overlay(Image(systemName: "fork.knife").foregroundColor(.secondary))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.foodName)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text("\(Int(entry.portionGrams)) g")
                    if let score = entry.nutriScore {
                        Text("·")
                        Text("NutriScore \(score)")
                            .foregroundColor(nutriScoreColor(entry.nutriScore))
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }

            Spacer()

            Text("\(Int(entry.kcal)) kcal")
                .font(.subheadline.bold())

            Button {
                showDeleteConfirm = true
            } label: {
                Image(systemName: "trash")
                    .font(.subheadline)
                    .foregroundColor(Color(red: 0.91, green: 0.30, blue: 0.24))
                    .padding(8)
                    .background(Color(red: 0.91, green: 0.30, blue: 0.24).opacity(0.1))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .confirmationDialog("Delete \(entry.foodName)?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { onDelete() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func nutriScoreColor(_ score: String?) -> Color {
        switch score {
        case "A": return Color(red: 0.0, green: 0.56, blue: 0.22)
        case "B": return Color(red: 0.51, green: 0.73, blue: 0.25)
        case "C": return Color(red: 0.98, green: 0.76, blue: 0.0)
        case "D": return Color(red: 0.98, green: 0.50, blue: 0.10)
        default:  return Color(red: 0.89, green: 0.19, blue: 0.19)
        }
    }
}
