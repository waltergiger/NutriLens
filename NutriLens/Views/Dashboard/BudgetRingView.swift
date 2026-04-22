import SwiftUI
import Charts

struct BudgetRingView: View {
    let consumed: Double
    let budget: Double

    @State private var animatedProgress: Double = 0
    @State private var shaking = false

    private var isOverBudget: Bool { consumed > budget }
    private var delta: Double { abs(budget - consumed) }
    private var progress: Double { budget > 0 ? min(consumed / budget, 1.2) : 0 }

    private var ringColor: Color {
        let ratio = budget > 0 ? consumed / budget : 0
        switch ratio {
        case ..<0.75: return Color(red: 0.18, green: 0.80, blue: 0.44)
        case 0.75..<0.90: return Color(red: 1.0, green: 0.76, blue: 0.03)
        case 0.90..<1.0: return Color(red: 1.0, green: 0.45, blue: 0.0)
        default: return Color(red: 0.91, green: 0.30, blue: 0.24)
        }
    }

    var body: some View {
        ZStack {
            // Background track ring
            Circle()
                .stroke(Color(.systemGray5), lineWidth: 22)
                .frame(width: 200, height: 200)

            // Progress arc
            Circle()
                .trim(from: 0, to: min(animatedProgress, 1.0))
                .stroke(ringColor, style: StrokeStyle(lineWidth: 22, lineCap: .round))
                .frame(width: 200, height: 200)
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.6), value: animatedProgress)

            // Overflow arc (red break indicator when over budget)
            if isOverBudget {
                let overProgress = (consumed - budget) / budget
                Circle()
                    .trim(from: 0, to: min(overProgress * 0.3, 0.15))
                    .stroke(
                        Color(red: 0.91, green: 0.30, blue: 0.24).opacity(0.5),
                        style: StrokeStyle(lineWidth: 22, lineCap: .round, dash: [6, 4])
                    )
                    .frame(width: 200, height: 200)
                    .rotationEffect(.degrees(-90 + 360 * min(1.0, progress)))
            }

            // Center label
            VStack(spacing: 4) {
                Circle()
                    .fill(isOverBudget ? Color(red: 0.91, green: 0.30, blue: 0.24) : Color(red: 0.18, green: 0.80, blue: 0.44))
                    .frame(width: 12, height: 12)
                Text(isOverBudget ? "\(Int(delta)) kcal" : "\(Int(delta)) kcal")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(isOverBudget ? Color(red: 0.91, green: 0.30, blue: 0.24) : .primary)
                Text(isOverBudget ? "over budget" : "remaining")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .offset(x: shaking ? 4 : 0)
        .onChange(of: consumed) { old, new in
            withAnimation(.easeInOut(duration: 0.6)) {
                animatedProgress = progress
            }
            // Shake when crossing budget threshold
            if old < budget && new >= budget {
                triggerShake()
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).delay(0.2)) {
                animatedProgress = progress
            }
        }
    }

    private func triggerShake() {
        let timing = [0.0, 0.07, 0.14, 0.21, 0.28, 0.35]
        let offsets: [CGFloat] = [0, -8, 8, -6, 6, 0]
        for (i, offset) in offsets.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + timing[i]) {
                withAnimation(.spring(response: 0.07)) {
                    shaking = offset != 0
                }
            }
        }
    }
}
