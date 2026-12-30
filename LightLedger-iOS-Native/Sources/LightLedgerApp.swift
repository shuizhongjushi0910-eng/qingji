import SwiftUI

@main
struct LightLedgerApp: App {
    @StateObject private var store = LedgerStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .onOpenURL { url in store.handleIncomingURL(url) }
                .onReceive(NotificationCenter.default.publisher(for: .lightLedgerShortcutCapture)) { note in
                    if let url = note.object as? URL { store.handleIncomingURL(url) }
                }
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var tab = 0
    @State private var showManual = false
    @State private var manualDateOverride = Date()
    @State private var showPlans = false
    @State private var showDailyLimit = false
    @State private var showMonthlyBudget = false
    @State private var editingRecord: TransactionRecord?

    var body: some View {
        ZStack(alignment: .bottom) {
            AtmosphericCanvasBackground()

            Group {
                if tab == 0 {
                    RecordsTabView(
                        onOpenPlans: { showPlans = true },
                        onOpenCalendar: { tab = 2 },
                        onOpenDailyLimit: { showDailyLimit = true },
                        onOpenMonthlyBudget: { showMonthlyBudget = true },
                        onEditRecord: { editingRecord = $0 }
                    )
                } else if tab == 1 {
                    StatsTabView(
                        onOpenCalendar: { tab = 2 },
                        onEditRecord: { editingRecord = $0 }
                    )
                } else if tab == 2 {
                    CalendarTabView(
                        onEditRecord: { editingRecord = $0 },
                        onAddForDate: { dt in
                            manualDateOverride = dt
                            showManual = true
                        }
                    )
                } else {
                    SettingsTabView(
                        onOpenPlans: { showPlans = true },
                        onOpenDailyLimit: { showDailyLimit = true },
                        onOpenMonthlyBudget: { showMonthlyBudget = true }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BottomGlassDock(selectedTab: $tab) {
                manualDateOverride = Date()
                showManual = true
            }

            if let capture = store.pendingCapture {
                Color.black.opacity(0.42)
                    .ignoresSafeArea()
                    .onTapGesture { store.pendingCapture = nil }
                let cats = store.categories(for: capture.entryType)
                let idx = cats.firstIndex(where: { $0.id == store.guessCategoryId(for: capture) }) ?? 0
                let guessedCatName = cats.indices.contains(idx) ? cats[idx].name : ""
                let matchedPlan = capture.entryType == .expense
                    ? store.matchPlan(merchant: capture.merchant, note: capture.suggestedNote, categoryName: guessedCatName)
                    : nil
                let planSpentMap = Dictionary(uniqueKeysWithValues: store.plans.map { ($0.id, store.monthlySpent(for: $0.id)) })
                VStack {
                    AuroraQuickEntryCardView(
                        payment: capture,
                        categories: cats,
                        initialIndex: idx,
                        plans: store.plans,
                        initialPlanId: matchedPlan?.id,
                        dailyLimit: store.dailyLimit,
                        dayCountedSpent: store.dailyCountedExpense(on: Date()),
                        planMonthlySpent: planSpentMap,
                        onCommit: { cat, note, planId in
                            store.addRecord(
                                amount: capture.amount,
                                merchant: capture.merchant,
                                note: note,
                                categoryId: cat.id,
                                paymentKind: capture.paymentKind,
                                entryType: capture.entryType,
                                planId: planId
                            )
                            store.pendingCapture = nil
                            store.triggerSuccessIsland()
                        },
                        onDismiss: { store.pendingCapture = nil }
                    )
                    .padding(.top, 56)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if store.showingSuccessIsland {
                SuccessCompletionIslandView {
                    store.showingSuccessIsland = false
                }
                .zIndex(200)
            }
        }
        .sheet(isPresented: $showManual) {
            ManualEntrySheet(initialDate: manualDateOverride).environmentObject(store)
        }
        .sheet(isPresented: $showPlans) {
            BudgetPlansManagerSheet().environmentObject(store)
        }
        .sheet(isPresented: $showDailyLimit) {
            DailyLimitSheet().environmentObject(store)
        }
        .sheet(isPresented: $showMonthlyBudget) {
            MonthlyBudgetSheet().environmentObject(store)
        }
        .sheet(item: $editingRecord) { rec in
            RecordEditorSheet(record: rec).environmentObject(store)
        }
    }
}

// MARK: - Tab 0: 明细 (Home Screen)

struct RecordsTabView: View {
    @EnvironmentObject var store: LedgerStore
    let onOpenPlans: () -> Void
    let onOpenCalendar: () -> Void
    let onOpenDailyLimit: () -> Void
    let onOpenMonthlyBudget: () -> Void
    let onEditRecord: (TransactionRecord) -> Void

    @State private var searchExpanded = false
    @State private var searchQuery = ""
    @AppStorage("plans_card_expanded") private var plansExpanded = false

    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let monthRecs = store.records.filter { cal.isDate($0.occurredAt, equalTo: now, toGranularity: .month) }
        let monthExp = monthRecs.filter { $0.entryType == .expense }.reduce(0) { $0 + $1.amount }
        let monthInc = monthRecs.filter { $0.entryType == .income }.reduce(0) { $0 + $1.amount }
        let todayTotal = store.records
            .filter { $0.entryType == .expense && cal.isDateInToday($0.occurredAt) }
            .reduce(0) { $0 + $1.amount }
        let todayCounted = store.dailyCountedExpense(on: now)
        let todayPlan = store.planExcludedExpense(on: now)
        let todayOver = store.dailyLimit > 0 && todayCounted > store.dailyLimit + 0.005

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("明细")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(LedgerTheme.ink)
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            searchExpanded.toggle()
                            if !searchExpanded { searchQuery = "" }
                        }
                    } label: {
                        Image(systemName: searchExpanded ? "xmark" : "magnifyingglass")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(LedgerTheme.muted)
                            .frame(width: 42, height: 42)
                            .background(Color.white.opacity(0.92), in: Circle())
                            .overlay(Circle().stroke(Color.white, lineWidth: 1))
                            .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                }

                if searchExpanded {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(LedgerTheme.muted)
                        TextField("搜索备注、商家或分类", text: $searchQuery)
                            .font(.system(size: 15))
                        if !searchQuery.isEmpty {
                            Button { searchQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(LedgerTheme.subtle)
                            }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LedgerTheme.line, lineWidth: 1))
                } else {
                    heroCard(monthExp: monthExp, monthInc: monthInc, monthCount: monthRecs.count,
                             todayTotal: todayTotal, todayCounted: todayCounted, todayPlan: todayPlan, todayOver: todayOver)

                    if !store.plans.isEmpty {
                        plansDashboardCard
                    }
                }

                recordsListSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 110)
        }
    }

    private func heroCard(monthExp: Double, monthInc: Double, monthCount: Int,
                          todayTotal: Double, todayCounted: Double, todayPlan: Double, todayOver: Bool) -> some View {
        let now = Date()
        let cal = Calendar.current
        let ymTitle = "\(cal.component(.year, from: now))年\(cal.component(.month, from: now))月"

        return ObsidianGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Text("\(ymTitle) · 本月支出")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer()
                    Button(action: onOpenPlans) {
                        Text("专项计划")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color(red: 218/255, green: 226/255, blue: 246/255))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(.white.opacity(0.11), in: Capsule())
                            .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 0.8))
                    }.buttonStyle(.plain)

                    Button(action: onOpenCalendar) {
                        HStack(spacing: 3) {
                            Text("账单日历")
                            Image(systemName: "chevron.right").font(.system(size: 9.5, weight: .bold))
                        }
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.white.opacity(0.11), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.28), lineWidth: 0.8))
                    }.buttonStyle(.plain)
                }

                StyledMoneyText(amount: monthExp, fontSize: 35, color: .white)

                HStack(spacing: 8) {
                    heroTile(title: todayOver ? "今日超额" : "今日支出",
                             value: "¥\(String(format: "%.2f", todayTotal))",
                             color: todayOver ? LedgerTheme.overOnDark : .white)
                        .onTapGesture(perform: onOpenDailyLimit)
                    heroTile(title: "本月收入",
                             value: "+¥\(String(format: "%.2f", monthInc))",
                             color: LedgerTheme.mintOnDark)
                    heroTile(title: "本月笔数",
                             value: "\(monthCount) 笔",
                             color: Color(red: 224/255, green: 236/255, blue: 230/255))
                }

                // Monthly Budget Strip
                Button(action: onOpenMonthlyBudget) {
                    VStack(alignment: .leading, spacing: 6) {
                        if store.monthlyBudget > 0 {
                            let rem = store.monthlyBudget - monthExp
                            let ratio = min(1.0, monthExp / store.monthlyBudget)
                            let daysInM = cal.range(of: .day, in: .month, for: now)?.count ?? 30
                            let daysLeft = max(1, daysInM - cal.component(.day, from: now) + 1)
                            let over = rem < -0.005
                            HStack {
                                Text(over
                                     ? "本月已超支 ¥\(LedgerTheme.compactYuan(-rem))"
                                     : "月预算剩余 ¥\(LedgerTheme.compactYuan(rem)) · 日均可用 ¥\(LedgerTheme.compactYuan(max(0, rem) / Double(daysLeft)))")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(over ? Color(red: 1, green: 0.70, blue: 0.67) : Color(red: 0.89, green: 0.95, blue: 0.92))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Int((ratio * 100).rounded()))%")
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.72))
                            }
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.white.opacity(0.16))
                                    Capsule()
                                        .fill(over ? LedgerTheme.overOnDark : ratio >= 0.8 ? LedgerTheme.amber : LedgerTheme.mintOnDark)
                                        .frame(width: max(4, g.size.width * CGFloat(ratio)))
                                }
                            }.frame(height: 4.5)
                        } else {
                            HStack {
                                Text("设置月度预算 · 自动计算每日可花额度")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.78))
                                Spacer()
                                Text("去设置 ›")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(LedgerTheme.mintOnDark)
                            }
                        }
                    }
                    .padding(10)
                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(.white.opacity(0.14), lineWidth: 0.7))
                }.buttonStyle(.plain)

                if store.dailyLimit > 0 {
                    let rem = store.dailyLimit - todayCounted
                    let ratio = min(1.0, todayCounted / store.dailyLimit)
                    let planSuffix = todayPlan > 0.004 ? " · 另有计划 ¥\(LedgerTheme.compactYuan(todayPlan))" : ""
                    Button(action: onOpenDailyLimit) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(todayOver
                                     ? "日常已超额 ¥\(LedgerTheme.compactYuan(-rem))（上限 ¥\(LedgerTheme.compactYuan(store.dailyLimit))\(planSuffix)）"
                                     : "日常剩余 ¥\(LedgerTheme.compactYuan(max(0, rem)))（上限 ¥\(LedgerTheme.compactYuan(store.dailyLimit))\(planSuffix)）")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(todayOver ? Color(red: 1, green: 0.74, blue: 0.71) : Color(red: 0.89, green: 0.95, blue: 0.92))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(Int(((todayCounted / store.dailyLimit) * 100).rounded()))%")
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(todayOver ? LedgerTheme.overOnDark : .white.opacity(0.72))
                            }
                            GeometryReader { g in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.white.opacity(0.16))
                                    Capsule()
                                        .fill(todayOver ? LedgerTheme.overOnDark : LedgerTheme.mintOnDark)
                                        .frame(width: max(4, g.size.width * CGFloat(ratio)))
                                }
                            }.frame(height: 4.5)
                        }
                        .padding(10)
                        .background((todayOver ? Color.red.opacity(0.18) : Color.white.opacity(0.07)),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(todayOver ? LedgerTheme.overOnDark.opacity(0.45) : Color.white.opacity(0.14), lineWidth: 0.75))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func heroTile(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.68))
            Text(value).font(.system(size: 13.5, weight: .bold).monospacedDigit()).foregroundStyle(color).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 9)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(.white.opacity(0.15), lineWidth: 0.7))
    }

    private var plansDashboardCard: some View {
        let totB = store.plans.reduce(0) { $0 + $1.monthlyBudget }
        let totS = store.plans.reduce(0) { $0 + store.monthlySpent(for: $1.id) }
        let anyOver = store.plans.contains { store.monthlySpent(for: $0.id) > $0.monthlyBudget + 0.005 }
        return FrostedGlassCard(radius: 22, padding: EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 14)) {
            VStack(alignment: .leading, spacing: plansExpanded ? 10 : 0) {
                HStack(spacing: 6) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { plansExpanded.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text("本月专项计划")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(LedgerTheme.ink)
                            Text(anyOver ? "\(store.plans.count)项 · 超预算" : "\(store.plans.count)项")
                                .font(.system(size: 10.5, weight: anyOver ? .bold : .medium))
                                .foregroundStyle(anyOver ? LedgerTheme.overRed : LedgerTheme.muted)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(anyOver ? LedgerTheme.overSoft : LedgerTheme.surfaceSubtle, in: Capsule())
                            Text("¥\(LedgerTheme.compactYuan(totS)) / ¥\(LedgerTheme.compactYuan(totB))")
                                .font(.system(size: 11.5, weight: anyOver ? .bold : .medium).monospacedDigit())
                                .foregroundStyle(anyOver ? LedgerTheme.overRed : LedgerTheme.muted)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                        }
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)

                    Button("管理", action: onOpenPlans)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LedgerTheme.green)
                        .padding(.horizontal, 9).padding(.vertical, 3.5)
                        .background(LedgerTheme.greenSoft, in: Capsule())

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { plansExpanded.toggle() }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(LedgerTheme.muted)
                            .rotationEffect(.degrees(plansExpanded ? 180 : 0))
                            .frame(width: 22, height: 22)
                    }.buttonStyle(.plain)
                }

                if plansExpanded {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(store.plans) { plan in
                            let spent = store.monthlySpent(for: plan.id)
                            let over = spent > plan.monthlyBudget + 0.005
                            let accent = over ? LedgerTheme.overRed : LedgerTheme.planAccent(plan.accentIndex)
                            let ratio = min(1.0, spent / max(1.0, plan.monthlyBudget))
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(spacing: 7) {
                                    Text(plan.icon)
                                        .font(.system(size: 15))
                                        .frame(width: 28, height: 28)
                                        .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    Text(plan.name).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(LedgerTheme.ink)
                                    if plan.excludeDailyLimit {
                                        Text("免计日限")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(accent.opacity(0.12), in: Capsule())
                                    }
                                    Spacer()
                                    Text("¥\(LedgerTheme.compactYuan(spent)) / ¥\(LedgerTheme.compactYuan(plan.monthlyBudget)) · \(over ? "超 ¥\(LedgerTheme.compactYuan(spent - plan.monthlyBudget))" : "剩 ¥\(LedgerTheme.compactYuan(max(0, plan.monthlyBudget - spent)))")")
                                        .font(.system(size: 11.5, weight: over ? .bold : .medium).monospacedDigit())
                                        .foregroundStyle(over ? LedgerTheme.overRed : LedgerTheme.muted)
                                }
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(LedgerTheme.line)
                                        Capsule().fill(accent).frame(width: max(4, g.size.width * CGFloat(ratio)))
                                    }
                                }.frame(height: 5)
                            }
                            .padding(10)
                            .background((over ? LedgerTheme.overSoft.opacity(0.6) : LedgerTheme.surfaceSubtle),
                                        in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .onTapGesture(perform: onOpenPlans)
                        }
                    }
                }
            }
        }
    }

    private var recordsListSection: some View {
        let q = searchExpanded ? searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() : ""
        let filtered = q.isEmpty ? store.records : store.records.filter { r in
            let cat = store.category(byId: r.categoryId)?.name ?? ""
            let pl = store.plan(byId: r.planId)?.name ?? ""
            return "\(r.note) \(r.merchant) \(cat) \(pl)".lowercased().contains(q)
        }
        let cal = Calendar.current
        let grouped = Dictionary(grouping: filtered) { cal.startOfDay(for: $0.occurredAt) }
        let sortedDays = grouped.keys.sorted(by: >)

        return VStack(alignment: .leading, spacing: 8) {
            if filtered.isEmpty {
                Text(q.isEmpty ? "暂无记录 · 点底部中心「＋」开始记账" : "未找到相关备注记录")
                    .font(.system(size: 14))
                    .foregroundStyle(LedgerTheme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 44)
            } else {
                ForEach(sortedDays, id: \.self) { dayStart in
                    let items = (grouped[dayStart] ?? []).sorted { $0.occurredAt > $1.occurredAt }
                    let dayExp = items.filter { $0.entryType == .expense }.reduce(0) { $0 + $1.amount }
                    let dayInc = items.filter { $0.entryType == .income }.reduce(0) { $0 + $1.amount }
                    let counted = store.dailyCountedExpense(on: dayStart)
                    let planExcl = store.planExcludedExpense(on: dayStart)
                    let dayOver = store.dailyLimit > 0 && counted > store.dailyLimit + 0.005
                    let overIds = store.overDailyLimitRecordIds(on: dayStart)

                    HStack(spacing: 6) {
                        Text(dayHeaderTitle(dayStart))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(dayOver ? LedgerTheme.overRed : LedgerTheme.muted)
                        Spacer()
                        if dayExp > 0.004 {
                            Text("支 ¥\(String(format: "%.2f", dayExp))")
                                .font(.system(size: 11.5, weight: dayOver ? .bold : .regular).monospacedDigit())
                                .foregroundStyle(dayOver ? LedgerTheme.overRed : LedgerTheme.subtle)
                        }
                        if planExcl > 0.004 {
                            Text("含计划 ¥\(LedgerTheme.compactYuan(planExcl))")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundStyle(LedgerTheme.planBlue)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(LedgerTheme.planBlueSoft, in: RoundedRectangle(cornerRadius: 7))
                        }
                        if dayOver {
                            Text("超额 ¥\(LedgerTheme.compactYuan(counted - store.dailyLimit))")
                                .font(.system(size: 10, weight: .bold).monospacedDigit())
                                .foregroundStyle(LedgerTheme.overRed)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(LedgerTheme.overSoft, in: RoundedRectangle(cornerRadius: 7))
                        }
                        if dayInc > 0.004 {
                            Text("收 +¥\(String(format: "%.2f", dayInc))")
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundStyle(LedgerTheme.subtle)
                        }
                    }
                    .padding(.top, 8)
                    .padding(.horizontal, 4)

                    ForEach(items) { rec in
                        RecordFrostedCardRow(record: rec, isOver: overIds.contains(rec.id))
                            .onTapGesture { onEditRecord(rec) }
                    }
                }
            }
        }
    }

    private func dayHeaderTitle(_ date: Date) -> String {
        let cal = Calendar.current
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        if cal.isDateInToday(date) { return "今天 · \(m)月\(d)日" }
        if cal.isDateInYesterday(date) { return "昨天 · \(m)月\(d)日" }
        let wds = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let wd = wds[max(0, min(6, cal.component(.weekday, from: date) - 1))]
        return "\(m)月\(d)日 · \(wd)"
    }
}

struct RecordFrostedCardRow: View {
    @EnvironmentObject var store: LedgerStore
    let record: TransactionRecord
    let isOver: Bool

    private static let timeFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        let cat = store.category(byId: record.categoryId)
        let plan = store.plan(byId: record.planId)
        let income = record.entryType == .income
        let title = record.note.isEmpty ? (cat?.name ?? "其他") : record.note
        let timeStr = Self.timeFmt.string(from: record.occurredAt)

        FrostedGlassCard(radius: 22, isOverLimit: isOver && !income,
                                padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 16)) {
            HStack(spacing: 12) {
                Text(cat?.icon ?? "✨")
                    .font(.system(size: 22))
                    .frame(width: 46, height: 46)
                    .background(LedgerTheme.categoryPastel(cat), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white, lineWidth: 0.9))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(LedgerTheme.ink)
                            .lineLimit(1)
                        if let plan {
                            Text("\(plan.icon) \(plan.name)")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(LedgerTheme.planBlue)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(LedgerTheme.planBlueSoft, in: RoundedRectangle(cornerRadius: 7))
                        }
                        if isOver && !income {
                            Text("超额")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(LedgerTheme.overRed)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(LedgerTheme.overSoft, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                    Text("\(timeStr) · \(record.merchant) · \(record.paymentKind)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(isOver && !income ? Color(red: 168/255, green: 88/255, blue: 82/255) : LedgerTheme.muted)
                        .lineLimit(1)
                }

                Spacer()

                StyledMoneyText(
                    amount: record.amount,
                    prefix: income ? "+" : "−",
                    fontSize: 16,
                    color: income ? LedgerTheme.green : (isOver ? LedgerTheme.overRed : LedgerTheme.ink),
                    prefixScale: 0.78,
                    decimalScale: 0.80
                )
            }
        }
    }
}

// MARK: - Tab 1: 统计 (Obsidian Curve Hero + Frosted White Breakdown)

struct StatsTabView: View {
    @EnvironmentObject var store: LedgerStore
    let onOpenCalendar: () -> Void
    let onEditRecord: (TransactionRecord) -> Void

    @State private var entryType: EntryType = .expense
    @State private var period = 1 // 0=日 1=周 2=月 3=年
    @State private var offsets = [0, 0, 0, 0]
    @State private var expandedCatId: String?

    var body: some View {
        let range = computeRange(period: period, offset: offsets[period])
        let inRange = store.records.filter { $0.entryType == entryType && $0.occurredAt >= range.start && $0.occurredAt < range.end }
        let prevTotal = store.records
            .filter { $0.entryType == entryType && $0.occurredAt >= range.prevStart && $0.occurredAt < range.start }
            .reduce(0) { $0 + $1.amount }
        let total = inRange.reduce(0) { $0 + $1.amount }
        let grouped = Dictionary(grouping: inRange, by: \.categoryId)
        let sorted = grouped.map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }, $0.value) }.sorted { $0.1 > $1.1 }
        let slices = sorted.map { ($0.1, LedgerTheme.categoryAccent(store.category(byId: $0.0))) }
        let curve = buildCurveSeries(inRange: inRange, start: range.start)
        let showingInc = entryType == .income

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("统计").font(.system(size: 30, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                    Spacer()
                    HStack(spacing: 2) {
                        segButton("支出", active: entryType == .expense) { entryType = .expense; expandedCatId = nil }
                        segButton("收入", active: entryType == .income) { entryType = .income; expandedCatId = nil }
                    }
                    .padding(3)
                    .background(Color(red: 16/255, green: 44/255, blue: 32/255).opacity(0.075), in: Capsule())
                    .frame(width: 128)
                }

                // 日 · 周 · 月 · 年 selector
                HStack(spacing: 2) {
                    ForEach(Array(["日", "周", "月", "年"].enumerated()), id: \.offset) { idx, lbl in
                        segButton(lbl, active: period == idx) {
                            if period == idx { offsets[idx] = 0 } else { period = idx }
                            expandedCatId = nil
                        }
                    }
                }
                .padding(3)
                .background(Color(red: 16/255, green: 44/255, blue: 32/255).opacity(0.075), in: RoundedRectangle(cornerRadius: 17, style: .continuous))

                // Pure-Black Smoked Obsidian Analytics Hero Card
                ObsidianGlassCard(padding: EdgeInsets(top: 14, leading: 18, bottom: 14, trailing: 18)) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Button { offsets[period] -= 1; expandedCatId = nil } label: {
                                Image(systemName: "chevron.left").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 30, height: 30).background(.white.opacity(0.11), in: Circle())
                            }.buttonStyle(.plain)

                            Button {
                                if offsets[period] < 0 { offsets[period] = 0 } else { onOpenCalendar() }
                            } label: {
                                Text(range.title)
                                    .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.94))
                                    .frame(maxWidth: .infinity)
                            }.buttonStyle(.plain)

                            Button { if offsets[period] < 0 { offsets[period] += 1; expandedCatId = nil } } label: {
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white.opacity(offsets[period] < 0 ? 1 : 0.3))
                                    .frame(width: 30, height: 30).background(.white.opacity(0.11), in: Circle())
                            }.buttonStyle(.plain).disabled(offsets[period] >= 0)
                        }

                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(range.prefix)总\(showingInc ? "收入" : "支出")")
                                    .font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.72))
                                StyledMoneyText(amount: total, fontSize: 33, color: showingInc ? LedgerTheme.mintOnDark : .white)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                Text(inRange.isEmpty ? "0 笔记录" : "\(inRange.count) 笔 · 均 ¥\(LedgerTheme.compactYuan(total / Double(inRange.count)))")
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.88))
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(.white.opacity(0.11), in: Capsule())
                                if !inRange.isEmpty && prevTotal > 0.01 {
                                    let pct = ((total - prevTotal) / prevTotal) * 100
                                    let up = pct >= 0
                                    let tint = showingInc
                                        ? (up ? LedgerTheme.mintOnDark : Color(red: 1, green: 0.66, blue: 0.62))
                                        : (up ? Color(red: 1, green: 0.66, blue: 0.62) : LedgerTheme.mintOnDark)
                                    Text("\(range.compareLabel) \(up ? "↑" : "↓")\(min(999, Int(abs(pct).rounded())))%")
                                        .font(.system(size: 11, weight: .bold).monospacedDigit())
                                        .foregroundStyle(tint)
                                }
                            }
                        }

                        SpendingCurveCanvasView(
                            values: curve.values,
                            labels: curve.labels,
                            fullLabels: curve.fullLabels,
                            defaultHighlight: curve.highlight,
                            income: showingInc
                        )
                        .frame(height: 124)
                    }
                }

                // Frosted White Breakdown Card (matches user's preference: white breakdown, black chart hero)
                FrostedGlassCard(radius: 26) {
                    if sorted.isEmpty {
                        Text(showingInc ? "该时段暂无收入" : "该时段暂无支出")
                            .font(.system(size: 14)).foregroundStyle(LedgerTheme.muted)
                            .frame(maxWidth: .infinity).padding(.vertical, 34)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(showingInc ? "收入构成" : "支出构成")
                                    .font(.system(size: 14, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                                Spacer()
                                Text("点开查看明细").font(.system(size: 11.5)).foregroundStyle(LedgerTheme.subtle)
                            }
                            ProportionStripView(slices: slices, total: total)

                            ForEach(Array(sorted.enumerated()), id: \.element.0) { idx, item in
                                let cat = store.category(byId: item.0)
                                let pct = total > 0 ? (item.1 / total) * 100 : 0
                                let acc = LedgerTheme.categoryAccent(cat)
                                let expanded = expandedCatId == item.0

                                if idx > 0 { Divider().padding(.leading, 54) }
                                VStack(alignment: .leading, spacing: 8) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            expandedCatId = expanded ? nil : item.0
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            Text(cat?.icon ?? "✨")
                                                .font(.system(size: 20))
                                                .frame(width: 42, height: 42)
                                                .background(LedgerTheme.categoryPastel(cat), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                            VStack(alignment: .leading, spacing: 7) {
                                                HStack(spacing: 6) {
                                                    Text(cat?.name ?? "其他").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(LedgerTheme.ink)
                                                    Text("\(item.2.count)笔")
                                                        .font(.system(size: 10.5)).foregroundStyle(LedgerTheme.muted)
                                                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                                                        .background(LedgerTheme.surfaceOrb, in: RoundedRectangle(cornerRadius: 7))
                                                    Spacer()
                                                    Text(String(format: "%.1f%%", pct)).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(LedgerTheme.subtle)
                                                    Text("¥\(String(format: "%.2f", item.1))").font(.system(size: 14.5, weight: .bold).monospacedDigit()).foregroundStyle(LedgerTheme.ink)
                                                    Image(systemName: "chevron.down")
                                                        .font(.system(size: 11, weight: .semibold))
                                                        .foregroundStyle(LedgerTheme.subtle)
                                                        .rotationEffect(.degrees(expanded ? 180 : 0))
                                                }
                                                GeometryReader { g in
                                                    ZStack(alignment: .leading) {
                                                        Capsule().fill(LedgerTheme.line)
                                                        Capsule().fill(acc).frame(width: max(6, g.size.width * CGFloat(pct / 100)))
                                                    }
                                                }.frame(height: 6)
                                            }
                                        }
                                    }.buttonStyle(.plain)

                                    if expanded {
                                        VStack(spacing: 0) {
                                            ForEach(item.2.sorted { $0.occurredAt > $1.occurredAt }) { rec in
                                                let p = store.plan(byId: rec.planId)
                                                Button { onEditRecord(rec) } label: {
                                                    HStack {
                                                        VStack(alignment: .leading, spacing: 2) {
                                                            HStack(spacing: 5) {
                                                                Text(rec.note.isEmpty ? rec.merchant : rec.note)
                                                                    .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(LedgerTheme.ink)
                                                                if let p {
                                                                    Text("\(p.icon) \(p.name)")
                                                                        .font(.system(size: 10, weight: .semibold))
                                                                        .foregroundStyle(LedgerTheme.planBlue)
                                                                        .padding(.horizontal, 5).padding(.vertical, 1.5)
                                                                        .background(LedgerTheme.planBlueSoft, in: RoundedRectangle(cornerRadius: 6))
                                                                }
                                                            }
                                                            Text(rec.merchant).font(.system(size: 11)).foregroundStyle(LedgerTheme.muted)
                                                        }
                                                        Spacer()
                                                        Text("¥\(String(format: "%.2f", rec.amount))")
                                                            .font(.system(size: 13.5, weight: .bold).monospacedDigit()).foregroundStyle(LedgerTheme.ink)
                                                    }
                                                    .padding(.vertical, 8)
                                                }.buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .background(LedgerTheme.surfaceSubtle, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                        .padding(.leading, 54)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 110)
        }
    }

    private func segButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: active ? .bold : .medium))
                .foregroundStyle(active ? LedgerTheme.ink : LedgerTheme.muted)
                .frame(maxWidth: .infinity).frame(height: 32)
                .background(active ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: active ? Color.black.opacity(0.06) : .clear, radius: 5, y: 2)
        }.buttonStyle(.plain)
    }

    private struct PeriodRange {
        let start: Date
        let end: Date
        let prevStart: Date
        let title: String
        let prefix: String
        let compareLabel: String
    }

    private func computeRange(period: Int, offset: Int) -> PeriodRange {
        let cal = Calendar.current
        let now = Date()
        if period == 0 {
            let s = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now))!
            let e = cal.date(byAdding: .day, value: 1, to: s)!
            let ps = cal.date(byAdding: .day, value: -1, to: s)!
            let m = cal.component(.month, from: s), d = cal.component(.day, from: s)
            let pfx = offset == 0 ? "今日" : offset == -1 ? "昨日" : "\(m)月\(d)日"
            return PeriodRange(start: s, end: e, prevStart: ps, title: "\(pfx) · \(m)月\(d)日", prefix: pfx, compareLabel: "较昨日")
        } else if period == 1 {
            let todayStart = cal.startOfDay(for: now)
            let wd = (cal.component(.weekday, from: todayStart) + 5) % 7
            let s = cal.date(byAdding: .day, value: -wd + offset * 7, to: todayStart)!
            let e = cal.date(byAdding: .day, value: 7, to: s)!
            let ps = cal.date(byAdding: .day, value: -7, to: s)!
            let eDisp = cal.date(byAdding: .day, value: 6, to: s)!
            let pfx = offset == 0 ? "本周" : offset == -1 ? "上周" : "当周"
            return PeriodRange(start: s, end: e, prevStart: ps,
                               title: "\(pfx) · \(cal.component(.month, from: s))月\(cal.component(.day, from: s))日 – \(cal.component(.month, from: eDisp))月\(cal.component(.day, from: eDisp))日",
                               prefix: pfx, compareLabel: "较上周")
        } else if period == 2 {
            let comps = cal.dateComponents([.year, .month], from: now)
            let base = cal.date(from: comps)!
            let s = cal.date(byAdding: .month, value: offset, to: base)!
            let e = cal.date(byAdding: .month, value: 1, to: s)!
            let ps = cal.date(byAdding: .month, value: -1, to: s)!
            let y = cal.component(.year, from: s), m = cal.component(.month, from: s)
            return PeriodRange(start: s, end: e, prevStart: ps,
                               title: "\(offset == 0 ? "本月 · " : "")\(y)年\(m)月",
                               prefix: offset == 0 ? "本月" : "\(m)月", compareLabel: "较上月")
        } else {
            let y = cal.component(.year, from: now) + offset
            let s = cal.date(from: DateComponents(year: y, month: 1, day: 1))!
            let e = cal.date(from: DateComponents(year: y + 1, month: 1, day: 1))!
            let ps = cal.date(from: DateComponents(year: y - 1, month: 1, day: 1))!
            return PeriodRange(start: s, end: e, prevStart: ps,
                               title: "\(offset == 0 ? "今年 · " : "")\(y)年",
                               prefix: offset == 0 ? "今年" : "\(y)年", compareLabel: "较上年")
        }
    }

    private func buildCurveSeries(inRange: [TransactionRecord], start: Date) -> (values: [Double], labels: [String], fullLabels: [String], highlight: Int) {
        let cal = Calendar.current
        if period == 0 {
            var vals = [Double](repeating: 0, count: 6)
            for r in inRange { vals[min(5, cal.component(.hour, from: r.occurredAt) / 4)] += r.amount }
            return (vals, ["0点", "4点", "8点", "12点", "16点", "20点"], ["凌晨", "清晨", "上午", "午间", "下午", "晚间"], -1)
        } else if period == 1 {
            var vals = [Double](repeating: 0, count: 7)
            var hl = -1
            for i in 0..<7 {
                let d = cal.date(byAdding: .day, value: i, to: start)!
                if cal.isDateInToday(d) { hl = i }
                vals[i] = inRange.filter { cal.isDate($0.occurredAt, inSameDayAs: d) }.reduce(0) { $0 + $1.amount }
            }
            return (vals, ["一", "二", "三", "四", "五", "六", "日"], ["周一", "周二", "周三", "周四", "周五", "周六", "周日"], hl)
        } else if period == 2 {
            let dim = cal.range(of: .day, in: .month, for: start)?.count ?? 30
            let m = cal.component(.month, from: start)
            var vals = [Double](repeating: 0, count: dim)
            var lbls = [String](repeating: "", count: dim)
            var fulls = [String](repeating: "", count: dim)
            for i in 0..<dim {
                let day = i + 1
                fulls[i] = "\(m)月\(day)日"
                lbls[i] = (day == 1 || day == 8 || day == 15 || day == 22 || day == dim) ? "\(day)日" : ""
                let d = cal.date(byAdding: .day, value: i, to: start)!
                vals[i] = inRange.filter { cal.isDate($0.occurredAt, inSameDayAs: d) }.reduce(0) { $0 + $1.amount }
            }
            return (vals, lbls, fulls, -1)
        } else {
            var vals = [Double](repeating: 0, count: 12)
            for r in inRange { vals[max(0, min(11, cal.component(.month, from: r.occurredAt) - 1))] += r.amount }
            let lbls = (0..<12).map { [0, 2, 4, 6, 8, 11].contains($0) ? "\($0 + 1)月" : "" }
            let fulls = (0..<12).map { "\($0 + 1)月" }
            let hl = offsets[3] == 0 ? cal.component(.month, from: Date()) - 1 : -1
            return (vals, lbls, fulls, hl)
        }
    }
}

// MARK: - Tab 2: 日历 (Forest-Obsidian Hero + 7-Column Frosted Calendar Grid)

struct CalendarTabView: View {
    @EnvironmentObject var store: LedgerStore
    let onEditRecord: (TransactionRecord) -> Void
    let onAddForDate: (Date) -> Void

    @State private var displayedMonth: Date = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!
    @State private var selectedDay: Int = Calendar.current.component(.day, from: Date())

    private struct DayInfo {
        let exp: Double
        let inc: Double
        let counted: Double
        let plan: Double
        let items: [TransactionRecord]
    }

    private struct MonthCalc {
        let dayTotals: [Int: DayInfo]
        let spendingDays: Int
        let peakDay: Int
        let avgExp: Double
    }

    private func computeMonthCalc(year: Int, month: Int, daysInMonth: Int,
                                  monthRecs: [TransactionRecord], monthExp: Double) -> MonthCalc {
        let cal = Calendar.current
        var dayTotals: [Int: DayInfo] = [:]
        var spendingDays = 0
        var peakDay = 0
        var peakAmt = 0.0
        for d in 1...daysInMonth {
            let dt = cal.date(from: DateComponents(year: year, month: month, day: d))!
            let items = monthRecs.filter { cal.component(.day, from: $0.occurredAt) == d }.sorted { $0.occurredAt > $1.occurredAt }
            let exp = items.filter { $0.entryType == .expense }.reduce(0) { $0 + $1.amount }
            let inc = items.filter { $0.entryType == .income }.reduce(0) { $0 + $1.amount }
            let counted = store.dailyCountedExpense(on: dt)
            let plan = store.planExcludedExpense(on: dt)
            if exp > 0.004 {
                spendingDays += 1
                if exp > peakAmt { peakAmt = exp; peakDay = d }
            }
            dayTotals[d] = DayInfo(exp: exp, inc: inc, counted: counted, plan: plan, items: items)
        }
        let avgExp = spendingDays > 0 ? monthExp / Double(spendingDays) : 0
        return MonthCalc(dayTotals: dayTotals, spendingDays: spendingDays, peakDay: peakDay, avgExp: avgExp)
    }

    var body: some View {
        let cal = Calendar.current
        let year = cal.component(.year, from: displayedMonth)
        let month = cal.component(.month, from: displayedMonth)
        let daysInMonth = cal.range(of: .day, in: .month, for: displayedMonth)?.count ?? 30
        let safeDay = max(1, min(daysInMonth, selectedDay))
        let firstWdMon = (cal.component(.weekday, from: displayedMonth) + 5) % 7
        let now = Date()
        let isTodayMonth = cal.component(.year, from: now) == year && cal.component(.month, from: now) == month
        let todayDay = isTodayMonth ? cal.component(.day, from: now) : -1
        let isTodaySelected = isTodayMonth && safeDay == todayDay

        let monthRecs = store.records.filter { cal.component(.year, from: $0.occurredAt) == year && cal.component(.month, from: $0.occurredAt) == month }
        let monthExp = monthRecs.filter { $0.entryType == .expense }.reduce(0) { $0 + $1.amount }
        let monthInc = monthRecs.filter { $0.entryType == .income }.reduce(0) { $0 + $1.amount }
        let balance = monthInc - monthExp

        let calc = computeMonthCalc(year: year, month: month, daysInMonth: daysInMonth, monthRecs: monthRecs, monthExp: monthExp)
        let dayTotals = calc.dayTotals
        let spendingDays = calc.spendingDays
        let peakDay = calc.peakDay
        let avgExp = calc.avgExp
        let selDate = cal.date(from: DateComponents(year: year, month: month, day: safeDay))!
        let selInfo = dayTotals[safeDay] ?? DayInfo(exp: 0, inc: 0, counted: 0, plan: 0, items: [])
        let selOver = store.dailyLimit > 0 && selInfo.counted > store.dailyLimit + 0.005
        let selOverIds = store.overDailyLimitRecordIds(on: selDate)
        let wds = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let selWd = wds[max(0, min(6, cal.component(.weekday, from: selDate) - 1))]

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("账单日历").font(.system(size: 30, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                    Spacer()
                    if !isTodaySelected {
                        Button("回到今天") {
                            displayedMonth = cal.date(from: cal.dateComponents([.year, .month], from: now))!
                            selectedDay = cal.component(.day, from: now)
                        }
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(LedgerTheme.green)
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(LedgerTheme.greenSoft, in: Capsule())
                    }
                }

                ForestObsidianHeroCard {
                    VStack(spacing: 11) {
                        HStack {
                            Button { shiftMonth(-1) } label: {
                                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 34, height: 34).background(.white.opacity(0.12), in: Circle())
                            }.buttonStyle(.plain)
                            Text("\(year)年\(month)月")
                                .font(.system(size: 16.5, weight: .semibold).monospacedDigit()).foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                            Button { shiftMonth(1) } label: {
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 34, height: 34).background(.white.opacity(0.12), in: Circle())
                            }.buttonStyle(.plain)
                        }
                        HStack(spacing: 7) {
                            calKpi("月支出", "¥\(String(format: "%.2f", monthExp))", .white)
                            calKpi("月收入", "+¥\(String(format: "%.2f", monthInc))", LedgerTheme.mintOnDark)
                            let balSign = balance > 0.004 ? "+" : balance < -0.004 ? "−" : ""
                            calKpi("月结余", "\(balSign)¥\(String(format: "%.2f", abs(balance)))", Color(red: 224/255, green: 236/255, blue: 230/255))
                        }
                        HStack {
                            Text(monthRecs.isEmpty ? "本月暂无记账记录" : spendingDays == 0 ? "本月共 \(monthRecs.count) 笔收入" : "消费 \(spendingDays) 天 · 日均 ¥\(String(format: "%.2f", avgExp))")
                                .font(.system(size: 11.5).monospacedDigit()).foregroundStyle(.white.opacity(0.80))
                            Spacer()
                            if peakDay > 0 {
                                Button { selectedDay = peakDay } label: {
                                    Text("峰值 \(peakDay)日 ›")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Color(red: 244/255, green: 209/255, blue: 152/255))
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(.white.opacity(0.12), in: Capsule())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }

                FrostedGlassCard(padding: EdgeInsets(top: 10, leading: 8, bottom: 9, trailing: 8)) {
                    VStack(spacing: 5) {
                        HStack(spacing: 3) {
                            ForEach(Array(["一", "二", "三", "四", "五", "六", "日"].enumerated()), id: \.offset) { idx, w in
                                Text(w)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(idx >= 5 ? LedgerTheme.subtle : LedgerTheme.muted)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3) {
                            ForEach(0..<firstWdMon, id: \.self) { _ in Color.clear.frame(height: 48) }
                            ForEach(1...daysInMonth, id: \.self) { d in
                                let info = dayTotals[d] ?? DayInfo(exp: 0, inc: 0, counted: 0, plan: 0, items: [])
                                let selected = d == safeDay
                                let isToday = d == todayDay
                                let over = store.dailyLimit > 0 && info.counted > store.dailyLimit + 0.005
                                let hasRec = !info.items.isEmpty
                                let incOnly = info.exp <= 0.004 && info.inc > 0.004
                                Button { selectedDay = d } label: {
                                    VStack(spacing: 1.5) {
                                        Text("\(d)")
                                            .font(.system(size: 13.5, weight: (selected || isToday || over) ? .bold : .medium).monospacedDigit())
                                            .foregroundStyle(selected ? .white : over ? LedgerTheme.overRed : isToday ? LedgerTheme.green : hasRec ? LedgerTheme.ink : LedgerTheme.muted)
                                        Text(info.exp > 0.004 ? "−\(LedgerTheme.compactCell(info.exp))" : info.inc > 0.004 ? "+\(LedgerTheme.compactCell(info.inc))" : " ")
                                            .font(.system(size: 9.2).monospacedDigit())
                                            .foregroundStyle(selected ? (over ? LedgerTheme.overOnDark : incOnly ? LedgerTheme.mintOnDark : .white.opacity(0.88)) : over ? LedgerTheme.overRed : incOnly ? LedgerTheme.green : LedgerTheme.muted)
                                            .lineLimit(1)
                                        Capsule()
                                            .fill(hasRec ? (selected ? .white.opacity(0.8) : over ? LedgerTheme.overRed : incOnly ? LedgerTheme.green : Color(red: 162/255, green: 210/255, blue: 183/255)) : .clear)
                                            .frame(width: 12, height: 2.5)
                                    }
                                    .frame(maxWidth: .infinity).frame(height: 48)
                                    .background(
                                        selected ? LedgerTheme.heroForestTop : over ? LedgerTheme.overSoft : isToday ? LedgerTheme.greenSoft : hasRec ? LedgerTheme.surfaceSubtle : .clear,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Selected Day Breakdown Header & Cards
                HStack(spacing: 6) {
                    Text("\(month)月\(safeDay)日 · \(selWd)")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                    if isTodaySelected {
                        Text("今天").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(LedgerTheme.green)
                            .padding(.horizontal, 7).padding(.vertical, 2).background(LedgerTheme.greenSoft, in: RoundedRectangle(cornerRadius: 7))
                    }
                    Spacer()
                    if selInfo.exp > 0.004 {
                        Text("支 ¥\(String(format: "%.2f", selInfo.exp))")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(selOver ? LedgerTheme.overRed : LedgerTheme.ink)
                    }
                    if selInfo.plan > 0.004 {
                        Text("含计划 ¥\(LedgerTheme.compactYuan(selInfo.plan))")
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .foregroundStyle(LedgerTheme.planBlue)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(LedgerTheme.planBlueSoft, in: RoundedRectangle(cornerRadius: 7))
                    }
                }

                if selInfo.items.isEmpty {
                    FrostedGlassCard {
                        VStack(spacing: 12) {
                            Text("这一天没有消费或收入记录").font(.system(size: 14)).foregroundStyle(LedgerTheme.muted)
                            Button("＋ 在 \(month)月\(safeDay)日 补记一笔") { onAddForDate(selDate) }
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(LedgerTheme.green)
                                .padding(.horizontal, 16).padding(.vertical, 9)
                                .background(LedgerTheme.greenSoft, in: Capsule())
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                    }
                } else {
                    ForEach(selInfo.items) { rec in
                        RecordFrostedCardRow(record: rec, isOver: selOverIds.contains(rec.id))
                            .onTapGesture { onEditRecord(rec) }
                    }
                    Button("＋ 在 \(month)月\(safeDay)日 再记一笔") { onAddForDate(selDate) }
                        .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(LedgerTheme.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 110)
        }
    }

    private func calKpi(_ cap: String, _ val: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(cap).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.68))
            Text(val).font(.system(size: 13.5, weight: .semibold).monospacedDigit()).foregroundStyle(color).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 9).padding(.horizontal, 5)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func shiftMonth(_ delta: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
            selectedDay = 1
        }
    }
}

// MARK: - Tab 3: 设置 (Frosted Settings + Obsidian Card Demo + Shortcuts Guide)

struct SettingsTabView: View {
    @EnvironmentObject var store: LedgerStore
    let onOpenPlans: () -> Void
    let onOpenDailyLimit: () -> Void
    let onOpenMonthlyBudget: () -> Void
    @State private var testInput = "支付宝碰一下支付成功\n当当网\n-128.00\n已优惠 ¥5.00\n完成"

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("设置").font(.system(size: 30, weight: .bold)).foregroundStyle(LedgerTheme.ink)

                FrostedGlassCard(padding: EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16)) {
                    VStack(spacing: 0) {
                        settingsRow(icon: "📌", bg: LedgerTheme.planBlueSoft, title: "专项计划预算",
                                    sub: "买书、AI 等另立月预算，免计每日上限",
                                    badge: store.plans.isEmpty ? "去添加" : "\(store.plans.count) 项",
                                    badgeColor: LedgerTheme.planBlue, action: onOpenPlans)
                        Divider()
                        settingsRow(icon: "🎯", bg: LedgerTheme.overSoft, title: "每日花销上限",
                                    sub: "超出后当日日常消费自动标红提醒",
                                    badge: store.dailyLimit > 0 ? "¥\(LedgerTheme.compactYuan(store.dailyLimit))/天" : "未设置",
                                    badgeColor: store.dailyLimit > 0 ? LedgerTheme.overRed : LedgerTheme.muted, action: onOpenDailyLimit)
                        Divider()
                        settingsRow(icon: "💰", bg: LedgerTheme.greenSoft, title: "月度总支出预算",
                                    sub: "首页黑曜石卡实时核算剩余与日均可用",
                                    badge: store.monthlyBudget > 0 ? "¥\(LedgerTheme.compactYuan(store.monthlyBudget))/月" : "未设置",
                                    badgeColor: store.monthlyBudget > 0 ? LedgerTheme.green : LedgerTheme.muted, action: onOpenMonthlyBudget)
                    }
                }

                FrostedGlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("黑曜石记账卡 · 现场体验").font(.system(size: 15, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                            Spacer()
                            Text("1:1 音效与动效").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(LedgerTheme.green)
                                .padding(.horizontal, 8).padding(.vertical, 3).background(LedgerTheme.greenSoft, in: Capsule())
                        }
                        TextEditor(text: $testInput)
                            .font(.system(size: 13))
                            .frame(height: 82)
                            .padding(6)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(LedgerTheme.line, lineWidth: 1))
                        Button {
                            if let parsed = PaymentTextParser.parse(testInput) {
                                store.pendingCapture = parsed
                            }
                        } label: {
                            Text("弹出黑曜石记账卡")
                                .font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .background(LinearGradient(colors: [Color(red: 24/255, green: 54/255, blue: 42/255), Color(red: 14/255, green: 34/255, blue: 26/255)],
                                                           startPoint: .top, endPoint: .bottom), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }

                FrostedGlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("iPhone 轻点背面自动记账（30 秒配置）")
                            .font(.system(size: 15, weight: .bold)).foregroundStyle(LedgerTheme.ink)
                        Text("1. 打开系统「快捷指令」→ 新建指令：截屏 → 从图像中提取文本 → 运行「轻记：自动识别并记账」")
                            .font(.system(size: 12.5)).foregroundStyle(LedgerTheme.muted)
                        Text("2. 前往 设置 › 辅助功能 › 触控 › 轻点背面 › 轻点两下 → 绑定该快捷指令")
                            .font(.system(size: 12.5)).foregroundStyle(LedgerTheme.muted)
                        Text("3. 付款后轻敲手机背面两下，立刻弹出黑曜石记账卡并自动匹配专项计划")
                            .font(.system(size: 12.5)).foregroundStyle(LedgerTheme.muted)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 110)
        }
    }

    private func settingsRow(icon: String, bg: Color, title: String, sub: String,
                             badge: String, badgeColor: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(icon).font(.system(size: 18))
                    .frame(width: 36, height: 36).background(bg, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(LedgerTheme.ink)
                    Text(sub).font(.system(size: 11.5)).foregroundStyle(LedgerTheme.muted)
                }
                Spacer()
                Text(badge).font(.system(size: 12.5, weight: .semibold).monospacedDigit()).foregroundStyle(badgeColor)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(LedgerTheme.subtle)
            }
            .padding(.vertical, 12)
        }.buttonStyle(.plain)
    }
}

// MARK: - 2-Stage Manual Entry Sheet (1:1 Android ManualEntryDialog)

struct ManualEntrySheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    let initialDate: Date

    @State private var entryType: EntryType = .expense
    @State private var occurredAt: Date = Date()
    @State private var stage = 1
    @State private var selectedCat: LedgerCategory?
    @State private var selectedPlanId: String?
    @State private var amountText = ""
    @State private var note = ""

    var body: some View {
        let isInc = entryType == .income
        let cats = store.categories(for: entryType)
        let pendingAmt = Double(amountText) ?? 0
        let activePlan = isInc ? nil : store.plan(byId: selectedPlanId)
        let dayCounted = store.dailyCountedExpense(on: occurredAt)
        let willOverDaily = !isInc && (activePlan == nil || !activePlan!.excludeDailyLimit)
            && store.dailyLimit > 0 && pendingAmt > 0 && (dayCounted + pendingAmt) > store.dailyLimit + 0.005

        ZStack {
            AtmosphericCanvasBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Header
                    HStack {
                        Button("取消") { dismiss() }
                            .font(.system(size: 14.5, weight: .medium)).foregroundStyle(LedgerTheme.muted)
                        Spacer()
                        HStack(spacing: 2) {
                            modeBtn("支出", active: entryType == .expense) { switchMode(.expense) }
                            modeBtn("收入", active: entryType == .income) { switchMode(.income) }
                        }
                        .padding(3)
                        .background(Color(red: 16/255, green: 44/255, blue: 32/255).opacity(0.08), in: Capsule())
                        .frame(width: 140)
                        Spacer()
                        DatePicker("", selection: $occurredAt, displayedComponents: .date)
                            .labelsHidden().scaleEffect(0.85)
                    }

                    if stage == 1 {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                            ForEach(Array(cats.enumerated()), id: \.element.id) { idx, cat in
                                Button {
                                    LedgerEarconPlayer.shared.playSelection(index: idx)
                                    selectedCat = cat
                                    if !isInc {
                                        selectedPlanId = store.matchPlan(merchant: "", note: note, categoryName: cat.name)?.id
                                    }
                                    withAnimation(.easeInOut(duration: 0.2)) { stage = 2 }
                                } label: {
                                    VStack(spacing: 6) {
                                        Text(cat.icon).font(.system(size: 22))
                                            .frame(width: 44, height: 44)
                                            .background(LedgerTheme.categoryPastel(cat), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                        Text(cat.name).font(.system(size: 12, weight: .medium)).foregroundStyle(LedgerTheme.ink)
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                                    .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }.buttonStyle(.plain)
                            }
                        }
                        Text("轻点分类开始记账").font(.system(size: 11)).foregroundStyle(LedgerTheme.subtle)
                    } else if let cat = selectedCat {
                        // Selected category pill
                        Button { withAnimation { stage = 1 } } label: {
                            FrostedGlassCard(radius: 20, padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 14)) {
                                HStack(spacing: 10) {
                                    Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).foregroundStyle(LedgerTheme.muted)
                                    Text(cat.icon).font(.system(size: 21))
                                        .frame(width: 40, height: 40)
                                        .background(LedgerTheme.categoryPastel(cat), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    Text(cat.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(LedgerTheme.ink)
                                    Spacer()
                                    Text("切换分类").font(.system(size: 11, weight: .medium)).foregroundStyle(LedgerTheme.muted)
                                        .padding(.horizontal, 10).padding(.vertical, 4).background(LedgerTheme.surfaceOrb, in: Capsule())
                                }
                            }
                        }.buttonStyle(.plain)

                        // Frosted Pearl-Jade Amount Well
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("金额").font(.system(size: 11, weight: .medium)).foregroundStyle(LedgerTheme.subtle)
                                Spacer()
                                if let p = activePlan, p.excludeDailyLimit {
                                    let rem = p.monthlyBudget - store.monthlySpent(for: p.id) - pendingAmt
                                    Text(rem < -0.005 ? "\(p.icon) 超计划预算 ¥\(LedgerTheme.compactYuan(-rem))" : "\(p.icon) 免计日限 · 剩 ¥\(LedgerTheme.compactYuan(max(0, rem)))")
                                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                        .foregroundStyle(rem < -0.005 ? LedgerTheme.overRed : LedgerTheme.planBlue)
                                } else if willOverDaily {
                                    Text("将超当日上限 ¥\(LedgerTheme.compactYuan(dayCounted + pendingAmt - store.dailyLimit))")
                                        .font(.system(size: 11, weight: .bold).monospacedDigit()).foregroundStyle(LedgerTheme.overRed)
                                } else {
                                    Text(isInc ? "收入" : "支出").font(.system(size: 11, weight: .medium)).foregroundStyle(isInc ? LedgerTheme.green : LedgerTheme.muted)
                                }
                            }
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("¥").font(.system(size: 26, weight: .light))
                                    .foregroundStyle(willOverDaily ? LedgerTheme.overRed : isInc ? LedgerTheme.green : LedgerTheme.muted)
                                TextField("0.00", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(willOverDaily ? LedgerTheme.overRed : isInc ? LedgerTheme.green : LedgerTheme.ink)
                            }
                        }
                        .padding(16)
                        .background(
                            (willOverDaily ? LedgerTheme.overSoft : isInc ? LedgerTheme.greenSoft.opacity(0.75) : Color.white.opacity(0.92)),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(willOverDaily ? LedgerTheme.overRed.opacity(0.42) : Color.white, lineWidth: 1))

                        if !isInc && !store.plans.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 7) {
                                    planChip(title: "日常花销", active: selectedPlanId == nil, accent: LedgerTheme.heroForestTop) { selectedPlanId = nil }
                                    ForEach(store.plans) { p in
                                        planChip(title: "\(p.icon) \(p.name)\(p.excludeDailyLimit ? " · 免计" : "")",
                                                 active: selectedPlanId == p.id, accent: LedgerTheme.planAccent(p.accentIndex)) {
                                            selectedPlanId = p.id
                                        }
                                    }
                                }
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(LedgerTheme.quickNotes(for: cat.name, income: isInc), id: \.self) { tag in
                                    Button(tag) { note = tag }
                                        .font(.system(size: 12, weight: .medium)).foregroundStyle(LedgerTheme.ink)
                                        .padding(.horizontal, 12).padding(.vertical, 6)
                                        .background(Color.white.opacity(0.9), in: Capsule())
                                }
                            }
                        }

                        TextField("添加备注（选填）", text: $note)
                            .padding(.horizontal, 15).frame(height: 46)
                            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Button {
                            guard pendingAmt > 0 else { return }
                            store.addRecord(amount: pendingAmt, merchant: "手动记账", note: note.trimmingCharacters(in: .whitespaces),
                                            categoryId: cat.id, paymentKind: "手动", entryType: entryType,
                                            occurredAt: occurredAt, planId: isInc ? nil : selectedPlanId)
                            dismiss()
                            store.triggerSuccessIsland()
                        } label: {
                            Text("完成")
                                .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(LinearGradient(colors: [Color(red: 24/255, green: 54/255, blue: 42/255), Color(red: 14/255, green: 34/255, blue: 26/255)],
                                                           startPoint: .top, endPoint: .bottom), in: Capsule())
                                .opacity(pendingAmt > 0 ? 1 : 0.42)
                        }
                        .buttonStyle(.plain)
                        .disabled(pendingAmt <= 0)
                    }
                }
                .padding(20)
            }
        }
        .onAppear { occurredAt = initialDate }
    }

    private func switchMode(_ next: EntryType) {
        guard next != entryType else { return }
        entryType = next
        LedgerEarconPlayer.shared.playTypeSwitch(income: next == .income)
        stage = 1; selectedCat = nil; selectedPlanId = nil
    }

    private func modeBtn(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: active ? .bold : .medium))
                .foregroundStyle(active ? LedgerTheme.ink : LedgerTheme.muted)
                .frame(maxWidth: .infinity).frame(height: 30)
                .background(active ? Color.white : Color.clear, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func planChip(title: String, active: Bool, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: active ? .bold : .medium))
                .foregroundStyle(active ? .white : LedgerTheme.ink)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(active ? accent : Color.white.opacity(0.9), in: Capsule())
        }.buttonStyle(.plain)
    }
}

// MARK: - Supporting Sheets (Budget, Limit, Plans, Record Editor)

struct MonthlyBudgetSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    @State private var inputText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("月度总支出预算（元）") {
                    TextField("例如 3000（留空关闭）", text: $inputText).keyboardType(.decimalPad)
                }
                Section {
                    Text("设置后将在首页黑曜石顶卡实时显示剩余预算与每日可花额度。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("月度支出预算")
            .onAppear { if store.monthlyBudget > 0 { inputText = String(format: "%.0f", store.monthlyBudget) } }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { store.setMonthlyBudget(Double(inputText) ?? 0); dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }
}

struct DailyLimitSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    @State private var inputText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("每日日常花销上限（元）") {
                    TextField("例如 100（留空关闭）", text: $inputText).keyboardType(.decimalPad)
                }
                Section {
                    Text("开启「不计入每日花销上限」的专项计划消费不会触发当日超额红警，改按各计划月度预算独立核算。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("每日花销上限")
            .onAppear { if store.dailyLimit > 0 { inputText = String(format: "%.0f", store.dailyLimit) } }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { store.setDailyLimit(Double(inputText) ?? 0); dismiss() }
                }
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }
}

struct RecordEditorSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    let record: TransactionRecord
    @State private var amountText = ""
    @State private var merchant = ""
    @State private var note = ""
    @State private var occurredAt = Date()
    @State private var selectedPlanId: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("金额", text: $amountText).keyboardType(.decimalPad)
                TextField("备注", text: $note)
                TextField("交易方", text: $merchant)
                DatePicker("时间", selection: $occurredAt)
                if record.entryType == .expense && !store.plans.isEmpty {
                    Picker("专项计划", selection: $selectedPlanId) {
                        Text("日常花销").tag(Optional<String>.none)
                        ForEach(store.plans) { p in
                            Text("\(p.icon) \(p.name)").tag(Optional(p.id))
                        }
                    }
                }
                Section {
                    Button("删除这笔记录", role: .destructive) {
                        store.deleteRecord(id: record.id)
                        dismiss()
                    }
                }
            }
            .navigationTitle("编辑记录")
            .onAppear {
                amountText = String(format: "%.2f", record.amount)
                merchant = record.merchant; note = record.note
                occurredAt = record.occurredAt; selectedPlanId = record.planId
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let val = Double(amountText), val > 0 {
                            store.updateRecord(id: record.id, amount: val, merchant: merchant, note: note,
                                               occurredAt: occurredAt, planId: selectedPlanId)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }
}

struct BudgetPlansManagerSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    @State private var editingPlan: BudgetPlan?
    @State private var showEditor = false

    var body: some View {
        let existingNorm = Set(store.plans.map { BudgetPlanMatcher.normalizeName($0.name) })
        let templates = BudgetPlan.presets.filter { !existingNorm.contains(BudgetPlanMatcher.normalizeName($0.name)) }

        ZStack {
            AtmosphericCanvasBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("专项计划")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(LedgerTheme.ink)
                        Spacer()
                        Button {
                            editingPlan = nil
                            showEditor = true
                        } label: {
                            Text("＋ 添加")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14).frame(height: 34)
                                .background(
                                    LinearGradient(colors: [Color(red: 24/255, green: 54/255, blue: 42/255), Color(red: 14/255, green: 34/255, blue: 26/255)],
                                                   startPoint: .top, endPoint: .bottom),
                                    in: Capsule()
                                )
                        }.buttonStyle(.plain)
                    }

                    if store.plans.isEmpty {
                        Text("点下方快捷添加，或点右上角自定义")
                            .font(.system(size: 13))
                            .foregroundStyle(LedgerTheme.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                    } else {
                        ForEach(store.plans) { plan in
                            let spent = store.monthlySpent(for: plan.id)
                            let over = spent > plan.monthlyBudget + 0.005
                            let accent = over ? LedgerTheme.overRed : LedgerTheme.planAccent(plan.accentIndex)
                            let ratio = min(1.0, spent / max(1.0, plan.monthlyBudget))

                            Button {
                                editingPlan = plan
                                showEditor = true
                            } label: {
                                FrostedGlassCard(radius: 18, isOverLimit: over,
                                                 padding: EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)) {
                                    VStack(spacing: 9) {
                                        HStack(spacing: 10) {
                                            Text(plan.icon)
                                                .font(.system(size: 17))
                                                .frame(width: 34, height: 34)
                                                .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                            HStack(spacing: 6) {
                                                Text(plan.name)
                                                    .font(.system(size: 14.5, weight: .semibold))
                                                    .foregroundStyle(LedgerTheme.ink)
                                                    .lineLimit(1)
                                                if plan.excludeDailyLimit {
                                                    Text("免计日限")
                                                        .font(.system(size: 10, weight: .medium))
                                                        .foregroundStyle(LedgerTheme.subtle)
                                                }
                                            }
                                            Spacer()
                                            HStack(spacing: 2) {
                                                Text("¥\(LedgerTheme.compactYuan(spent))")
                                                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                                                    .foregroundStyle(over ? LedgerTheme.overRed : LedgerTheme.ink)
                                                Text("/ ¥\(LedgerTheme.compactYuan(plan.monthlyBudget))")
                                                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                                                    .foregroundStyle(LedgerTheme.subtle)
                                            }
                                            Image(systemName: "chevron.right")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(LedgerTheme.subtle)
                                        }
                                        GeometryReader { g in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(LedgerTheme.line)
                                                Capsule().fill(accent).frame(width: max(4, g.size.width * CGFloat(ratio)))
                                            }
                                        }.frame(height: 4)
                                    }
                                }
                            }.buttonStyle(.plain)
                        }
                    }

                    if !templates.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(templates) { tpl in
                                    Button {
                                        store.savePlan(BudgetPlan(
                                            name: tpl.name, icon: tpl.icon, monthlyBudget: tpl.monthlyBudget,
                                            excludeDailyLimit: true, keywords: tpl.keywords, accentIndex: tpl.accentIndex
                                        ))
                                    } label: {
                                        Text("＋ \(tpl.icon) \(tpl.name)")
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(LedgerTheme.ink)
                                            .padding(.horizontal, 12).padding(.vertical, 7)
                                            .background(Color.white.opacity(0.92), in: Capsule())
                                            .overlay(Capsule().stroke(.white, lineWidth: 1))
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(20)
            }
        }
        .sheet(isPresented: $showEditor) {
            PlanEditorSheet(existing: editingPlan).environmentObject(store)
        }
    }
}

struct IconCatalogPickerSheet: View {
    @Binding var selectedIcon: String
    @Environment(\.dismiss) var dismiss
    @State private var selectedGroupIndex = 0
    @State private var customText = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        let groups = IconCatalog.groups
        let activeGroup = groups[min(selectedGroupIndex, max(0, groups.count - 1))]
        let cleanCurrent = selectedIcon.replacingOccurrences(of: "\u{FE0F}", with: "")

        ZStack {
            AtmosphericCanvasBackground()
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("选择图标")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(LedgerTheme.ink)
                    Spacer()
                    Button("关闭") { dismiss() }
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(LedgerTheme.muted)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(Array(groups.enumerated()), id: \.element.id) { idx, grp in
                            let active = idx == selectedGroupIndex
                            Button {
                                selectedGroupIndex = idx
                            } label: {
                                Text(grp.title)
                                    .font(.system(size: 12, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? .white : LedgerTheme.muted)
                                    .padding(.horizontal, 11).padding(.vertical, 6)
                                    .background(active ? LedgerTheme.green : Color.white.opacity(0.9), in: Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                }

                Text("\(activeGroup.title) · \(activeGroup.icons.count) 个图标")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LedgerTheme.muted)

                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(activeGroup.icons, id: \.self) { ic in
                            let sel = ic.replacingOccurrences(of: "\u{FE0F}", with: "") == cleanCurrent
                            Button {
                                selectedIcon = ic
                                dismiss()
                            } label: {
                                Text(ic)
                                    .font(.system(size: 24))
                                    .frame(maxWidth: .infinity).frame(height: 48)
                                    .background(sel ? LedgerTheme.greenSoft : Color.white.opacity(0.92),
                                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(sel ? LedgerTheme.green : Color.white, lineWidth: sel ? 1.4 : 0.8))
                            }.buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("自定义任意表情或单字，如 🍣", text: $customText)
                        .font(.system(size: 14))
                        .padding(.horizontal, 12).frame(height: 42)
                        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button("使用") {
                        let raw = customText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !raw.isEmpty else { return }
                        selectedIcon = String(raw.prefix(2))
                        dismiss()
                    }
                    .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(height: 42)
                    .background(
                        LinearGradient(colors: [Color(red: 24/255, green: 54/255, blue: 42/255), Color(red: 14/255, green: 34/255, blue: 26/255)],
                                       startPoint: .top, endPoint: .bottom),
                        in: Capsule()
                    )
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .onAppear {
            if let found = IconCatalog.groups.firstIndex(where: { grp in
                grp.icons.contains { $0.replacingOccurrences(of: "\u{FE0F}", with: "") == cleanCurrent }
            }) {
                selectedGroupIndex = found
            }
        }
    }
}

struct PlanEditorSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    let existing: BudgetPlan?

    @State private var name = ""
    @State private var icon = "📚"
    @State private var budgetText = ""
    @State private var excludeDaily = true
    @State private var keywords = ""
    @State private var showIconPicker = false
    @State private var showKeywords = false
    @State private var duplicateTarget: BudgetPlan?
    @State private var showDuplicateAlert = false

    var body: some View {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let valid = !trimmedName.isEmpty && (Double(budgetText) ?? 0) > 0
        let kwOverlaps = showKeywords
            ? BudgetPlanMatcher.findOverlappingKeywords(in: store.plans, candidateKeywords: keywords, excludingId: existing?.id)
            : []

        ZStack {
            AtmosphericCanvasBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack {
                        Text(existing == nil ? "新建计划" : "编辑计划")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(LedgerTheme.ink)
                        Spacer()
                        if let existing {
                            Button("删除") {
                                store.deletePlan(id: existing.id)
                                dismiss()
                            }
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(LedgerTheme.overRed)
                        }
                    }

                    // Row 1: Full Icon Catalog Orb + Name
                    HStack(spacing: 10) {
                        Button { showIconPicker = true } label: {
                            Text(icon)
                                .font(.system(size: 24))
                                .frame(width: 50, height: 50)
                                .background(Color.white.opacity(0.95), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(LedgerTheme.ink.opacity(0.14), lineWidth: 1))
                        }.buttonStyle(.plain)
                        TextField("计划名称（如 买书 / AI）", text: $name)
                            .font(.system(size: 15.5, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 50)
                            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    // Row 2: Monthly Budget
                    HStack(spacing: 8) {
                        Text("¥").font(.system(size: 20, weight: .semibold)).foregroundStyle(LedgerTheme.muted)
                        TextField("月度预算，如 300", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                        Text("/ 月").font(.system(size: 12)).foregroundStyle(LedgerTheme.subtle)
                    }
                    .padding(.horizontal, 15).frame(height: 52)
                    .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Row 3: Minimal Toggle
                    Toggle("不计入每日上限", isOn: $excludeDaily)
                        .font(.system(size: 14.5, weight: .semibold))
                        .tint(LedgerTheme.green)
                        .padding(.horizontal, 15).frame(height: 50)
                        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Optional Collapsed Keywords + Live Overlap Hint
                    Button { withAnimation { showKeywords.toggle() } } label: {
                        HStack {
                            Text(keywords.trimmingCharacters(in: .whitespaces).isEmpty ? "自动匹配关键词（选填）" : "自动匹配关键词 · 已配置")
                                .font(.system(size: 12.5)).foregroundStyle(LedgerTheme.muted)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(LedgerTheme.subtle)
                                .rotationEffect(.degrees(showKeywords ? 180 : 0))
                        }
                        .padding(.horizontal, 4).padding(.vertical, 4)
                    }.buttonStyle(.plain)

                    if showKeywords {
                        TextField("逗号分隔，如 当当,OpenAI,Claude", text: $keywords)
                            .font(.system(size: 13.5))
                            .padding(.horizontal, 14).frame(height: 44)
                            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        if !kwOverlaps.isEmpty {
                            Text("重复词提示：\(kwOverlaps.prefix(3).joined(separator: "、"))，消费时优先匹配更长词，绝不重复记账")
                                .font(.system(size: 11))
                                .foregroundStyle(Color(red: 198/255, green: 122/255, blue: 24/255))
                                .padding(.horizontal, 4)
                        }
                    }

                    HStack(spacing: 10) {
                        Button("取消") { dismiss() }
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(LedgerTheme.muted)
                            .frame(width: 78, height: 48)
                            .background(Color.white.opacity(0.9), in: Capsule())
                        Button {
                            guard let b = Double(budgetText), b > 0, !trimmedName.isEmpty else { return }
                            if let dup = BudgetPlanMatcher.findDuplicateByName(in: store.plans, candidate: trimmedName, excludingId: existing?.id) {
                                duplicateTarget = dup
                                showDuplicateAlert = true
                                return
                            }
                            let accentIdx = existing?.accentIndex ?? abs(icon.hashValue) % 6
                            store.savePlan(BudgetPlan(
                                id: existing?.id ?? UUID().uuidString,
                                name: trimmedName,
                                icon: icon.isEmpty ? "📌" : icon,
                                monthlyBudget: b,
                                excludeDailyLimit: excludeDaily,
                                keywords: keywords.trimmingCharacters(in: .whitespacesAndNewlines),
                                accentIndex: accentIdx
                            ))
                            dismiss()
                        } label: {
                            Text("保存")
                                .font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 48)
                                .background(
                                    LinearGradient(colors: [Color(red: 24/255, green: 54/255, blue: 42/255), Color(red: 14/255, green: 34/255, blue: 26/255)],
                                                   startPoint: .top, endPoint: .bottom),
                                    in: Capsule()
                                )
                                .opacity(valid ? 1 : 0.42)
                        }
                        .buttonStyle(.plain)
                        .disabled(!valid)
                    }
                    .padding(.top, 6)
                }
                .padding(20)
            }
        }
        .sheet(isPresented: $showIconPicker) {
            IconCatalogPickerSheet(selectedIcon: $icon)
        }
        .alert("发现同名计划", isPresented: $showDuplicateAlert, presenting: duplicateTarget) { target in
            Button("返回改名", role: .cancel) {}
            Button(existing == nil ? "合并更新" : "合并计划") {
                guard let b = Double(budgetText), b > 0 else { return }
                let mergedKw = BudgetPlanMatcher.mergeKeywords(target.keywords, keywords)
                let accentIdx = abs(icon.hashValue) % 6
                store.mergePlan(
                    sourceId: existing?.id,
                    intoTargetId: target.id,
                    icon: icon,
                    monthlyBudget: b,
                    excludeDailyLimit: excludeDaily,
                    mergedKeywords: mergedKw,
                    accentIndex: accentIdx
                )
                dismiss()
            }
        } message: { target in
            if let existing {
                Text("「\(target.name)」已存在。合并后会将「\(existing.name)」的历史账单全部并入「\(target.name)」，月预算更新为 ¥\(budgetText)，并去重合并关键词，不丢记录也不重复计账。")
            } else {
                Text("「\(target.name)」已存在（当前月预算 ¥\(LedgerTheme.compactYuan(target.monthlyBudget))）。合并更新会将预算更新为 ¥\(budgetText) 并去重合并关键词，已有账单全部保留。")
            }
        }
        .onAppear {
            if let p = existing {
                name = p.name; icon = p.icon
                budgetText = LedgerTheme.compactYuan(p.monthlyBudget)
                excludeDaily = p.excludeDailyLimit; keywords = p.keywords
            }
        }
    }
}
