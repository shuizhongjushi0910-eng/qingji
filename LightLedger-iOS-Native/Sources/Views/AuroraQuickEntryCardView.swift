import SwiftUI
import UIKit

/// Pure-Black Smoked Obsidian Liquid Glass quick-entry card (v0.28.56) with
/// automatic special budget plan matching & daily-limit isolation.
struct AuroraQuickEntryCardView: View {
    let payment: ParsedPayment
    let categories: [LedgerCategory]
    let plans: [BudgetPlan]
    let dailyLimit: Double
    let dayCountedSpent: Double
    let planMonthlySpent: [String: Double]
    @State var selectedIndex: Int
    @State var selectedPlanId: String?
    @State var noteText: String
    @State private var orbitAngle: Double = -38
    @State private var saved = false
    let onCommit: (LedgerCategory, String, String?) -> Void
    let onDismiss: () -> Void

    init(payment: ParsedPayment, categories: [LedgerCategory], initialIndex: Int,
         plans: [BudgetPlan] = [], initialPlanId: String? = nil,
         dailyLimit: Double = 0, dayCountedSpent: Double = 0,
         planMonthlySpent: [String: Double] = [:],
         onCommit: @escaping (LedgerCategory, String, String?) -> Void,
         onDismiss: @escaping () -> Void) {
        self.payment = payment
        self.categories = categories
        self.plans = payment.entryType == .income ? [] : plans
        self.dailyLimit = dailyLimit
        self.dayCountedSpent = dayCountedSpent
        self.planMonthlySpent = planMonthlySpent
        self._selectedIndex = State(initialValue: min(max(0, initialIndex), max(0, categories.count - 1)))
        self._selectedPlanId = State(initialValue: payment.entryType == .income ? nil : initialPlanId)
        self._noteText = State(initialValue: payment.suggestedNote.isEmpty ? payment.merchant : payment.suggestedNote)
        self.onCommit = onCommit
        self.onDismiss = onDismiss
    }

    private var activePlan: BudgetPlan? {
        guard let id = selectedPlanId else { return nil }
        return plans.first { $0.id == id }
    }

    private var projectedOverAmount: Double {
        guard payment.entryType == .expense else { return 0 }
        if let plan = activePlan, plan.excludeDailyLimit {
            let spent = planMonthlySpent[plan.id] ?? 0
            let over = spent + payment.amount - plan.monthlyBudget
            return over > 0.005 ? over : 0
        }
        guard dailyLimit > 0 else { return 0 }
        let over = dayCountedSpent + payment.amount - dailyLimit
        return over > 0.005 ? over : 0
    }

    var body: some View {
        let income = payment.entryType == .income
        let overLimit = !income && projectedOverAmount > 0.005
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: income
                            ? [Color(red: 0.05, green: 0.07, blue: 0.06), Color(red: 0.01, green: 0.015, blue: 0.015)]
                            : [Color(red: 0.06, green: 0.063, blue: 0.07), Color(red: 0.012, green: 0.012, blue: 0.016)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(
                            AngularGradient(
                                colors: income
                                    ? [.mint, .white, .mint.opacity(0.6), .white.opacity(0.35), .mint]
                                    : overLimit
                                    ? [Color(red: 1, green: 0.56, blue: 0.52), Color(red: 0.92, green: 0.28, blue: 0.24), .white.opacity(0.4), Color(red: 1, green: 0.56, blue: 0.52)]
                                    : [.white.opacity(0.82), .gray.opacity(0.45), .white.opacity(0.22), .white.opacity(0.70), .white.opacity(0.82)],
                                center: .center,
                                angle: .degrees(orbitAngle)
                            ),
                            lineWidth: 1.3
                        )
                )

            if saved {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.9), lineWidth: 2.8)
                            .frame(width: 64, height: 64)
                            .shadow(color: .white.opacity(0.45), radius: 14)
                        Image(systemName: "checkmark")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    Text("已记账")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 64)
            } else {
                VStack(spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(income ? "+¥" : "¥")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(income ? Color.mint : overLimit ? Color(red: 1, green: 0.56, blue: 0.52) : Color.white.opacity(0.68))
                            Text(String(format: "%.2f", payment.amount))
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(income ? Color.mint : overLimit ? Color(red: 1, green: 0.48, blue: 0.44) : .white)
                        }
                        Spacer()
                        TextField("✎ 备注", text: $noteText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .frame(maxWidth: 150)
                            .background(Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.28), lineWidth: 0.9))
                    }

                    if !income && (!plans.isEmpty || overLimit) {
                        HStack(spacing: 6) {
                            if !plans.isEmpty {
                                Button {
                                    cyclePlan()
                                } label: {
                                    Text(activePlan.map { "\($0.icon) \($0.name) ↻" } ?? "日常花销 ↻")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(activePlan == nil ? Color.white.opacity(0.82) : Color(red: 0.72, green: 0.84, blue: 1.0))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background((activePlan == nil ? Color.white.opacity(0.10) : Color.blue.opacity(0.28)), in: Capsule())
                                        .overlay(Capsule().stroke((activePlan == nil ? Color.white.opacity(0.24) : Color.blue.opacity(0.65)), lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                            }
                            if let plan = activePlan, plan.excludeDailyLimit {
                                let spent = planMonthlySpent[plan.id] ?? 0
                                let rem = plan.monthlyBudget - spent - payment.amount
                                if rem < -0.005 {
                                    Text(String(format: "超计划预算 ¥%.0f", -rem))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Color(red: 1, green: 0.72, blue: 0.70))
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(Color.red.opacity(0.26), in: Capsule())
                                } else {
                                    Text(String(format: "免计日限额 · 剩 ¥%.0f", max(0, rem)))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Color.mint)
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(Color.mint.opacity(0.16), in: Capsule())
                                }
                            } else if overLimit {
                                Text(String(format: "已超今日上限 · 超 ¥%.0f", projectedOverAmount))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Color(red: 1, green: 0.72, blue: 0.70))
                                    .padding(.horizontal, 9).padding(.vertical, 4)
                                    .background(Color.red.opacity(0.26), in: Capsule())
                            }
                            Spacer()
                        }
                    }

                    Rectangle()
                        .fill(LinearGradient(colors: [.clear, .white.opacity(0.32), .clear],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(height: 1)

                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 6) {
                                ForEach(Array(categories.enumerated()), id: \.element.id) { idx, cat in
                                    let active = idx == selectedIndex
                                    Button {
                                        if active {
                                            commit(cat)
                                        } else {
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                                selectedIndex = idx
                                                orbitAngle += 56
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            ZStack {
                                                if active {
                                                    Circle()
                                                        .fill(RadialGradient(
                                                            colors: [Color.white.opacity(0.22), Color.white.opacity(0.06), .clear],
                                                            center: .center, startRadius: 2, endRadius: 27))
                                                        .frame(width: 54, height: 54)
                                                    Circle()
                                                        .trim(from: 0.08, to: 0.46)
                                                        .stroke(income ? Color.mint : Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                                        .frame(width: 44, height: 44)
                                                        .rotationEffect(.degrees(orbitAngle))
                                                }
                                                Text(cat.icon)
                                                    .font(.system(size: active ? 26 : 19))
                                            }
                                            .frame(width: 54, height: 54)

                                            Text(cat.name)
                                                .font(.system(size: active ? 23 : 16, weight: active ? .bold : .regular))
                                                .foregroundStyle(active ? .white : Color.white.opacity(0.45))

                                            Spacer()

                                            if active {
                                                Image(systemName: "chevron.right.2")
                                                    .font(.system(size: 14, weight: .semibold))
                                                    .foregroundStyle(.white.opacity(0.85))
                                            }
                                        }
                                        .padding(.horizontal, 6)
                                        .frame(height: 58)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .id(cat.id)
                                }
                            }
                        }
                        .frame(height: 176)
                        .onAppear {
                            if categories.indices.contains(selectedIndex) {
                                proxy.scrollTo(categories[selectedIndex].id, anchor: .center)
                            }
                        }
                    }

                    HStack {
                        HStack(spacing: 5) {
                            ForEach(0..<min(categories.count, 10), id: \.self) { i in
                                Capsule()
                                    .fill(i == selectedIndex ? Color.white : Color.white.opacity(0.24))
                                    .frame(width: i == selectedIndex ? 18 : 5, height: 4.5)
                            }
                        }
                        Spacer()
                        Text("轻点当前分类确认")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.48))
                    }
                }
                .padding(18)
            }
        }
        .padding(.horizontal, 14)
        .shadow(color: Color.black.opacity(0.36), radius: 24, y: 12)
    }

    private func cyclePlan() {
        guard !plans.isEmpty else { return }
        if selectedPlanId == nil {
            selectedPlanId = plans.first?.id
        } else if let idx = plans.firstIndex(where: { $0.id == selectedPlanId }), idx + 1 < plans.count {
            selectedPlanId = plans[idx + 1].id
        } else {
            selectedPlanId = nil
        }
    }

    private func commit(_ cat: LedgerCategory) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { saved = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.70) {
            onCommit(cat, noteText.trimmingCharacters(in: .whitespacesAndNewlines), selectedPlanId)
        }
    }
}
