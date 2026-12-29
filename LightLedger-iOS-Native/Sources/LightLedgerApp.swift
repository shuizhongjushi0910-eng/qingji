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
    @State private var showPlans = false
    @State private var showDailyLimit = false

    var body: some View {
        ZStack {
            TabView(selection: $tab) {
                RecordsTabView(showManual: $showManual, showPlans: $showPlans, showDailyLimit: $showDailyLimit)
                    .tabItem { Label("明细", systemImage: "list.bullet.rectangle") }
                    .tag(0)
                CalendarTabView()
                    .tabItem { Label("日历", systemImage: "calendar") }
                    .tag(1)
                StatsTabView()
                    .tabItem { Label("统计", systemImage: "chart.bar.xaxis") }
                    .tag(2)
                ShortcutsSetupView(showPlans: $showPlans, showDailyLimit: $showDailyLimit)
                    .tabItem { Label("设置", systemImage: "slider.horizontal.3") }
                    .tag(3)
            }
            .tint(Color(red: 0.10, green: 0.53, blue: 0.33))

            if let capture = store.pendingCapture {
                Color.black.opacity(0.36)
                    .ignoresSafeArea()
                    .onTapGesture { store.pendingCapture = nil }
                let cats = store.categories(for: capture.entryType)
                let idx = cats.firstIndex(where: { $0.id == store.guessCategoryId(for: capture) }) ?? 0
                let guessedCatName = cats.indices.contains(idx) ? cats[idx].name : ""
                let matchedPlan = capture.entryType == .expense
                    ? store.matchPlan(merchant: capture.merchant, note: capture.suggestedNote, categoryName: guessedCatName)
                    : nil
                let planSpentMap = Dictionary(uniqueKeysWithValues: store.plans.map { ($0.id, store.monthlySpent(for: $0.id)) })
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
                    },
                    onDismiss: { store.pendingCapture = nil }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showManual) {
            ManualQuickSheet().environmentObject(store)
        }
        .sheet(isPresented: $showPlans) {
            BudgetPlansManagerSheet().environmentObject(store)
        }
        .sheet(isPresented: $showDailyLimit) {
            DailyLimitSheet().environmentObject(store)
        }
    }
}

struct RecordsTabView: View {
    @EnvironmentObject var store: LedgerStore
    @Binding var showManual: Bool
    @Binding var showPlans: Bool
    @Binding var showDailyLimit: Bool

    var body: some View {
        let cal = Calendar.current
        let monthExp = store.records
            .filter { $0.entryType == .expense && cal.isDate($0.occurredAt, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
        let monthInc = store.records
            .filter { $0.entryType == .income && cal.isDate($0.occurredAt, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
        let todayCounted = store.dailyCountedExpense(on: Date())
        let todayPlan = store.planExcludedExpense(on: Date())
        let todayOver = store.dailyLimit > 0 && todayCounted > store.dailyLimit + 0.005
        let todayOverIds = store.overDailyLimitRecordIds(on: Date())

        NavigationStack {
            List {
                // Pure-Black Smoked Obsidian Hero Card
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("本月总支出")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.68))
                            Spacer()
                            Button { showPlans = true } label: {
                                Text("专项计划 ›")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(.white.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        Text("¥" + String(format: "%.2f", monthExp))
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(todayOver ? "今日日常超额" : "今日日常")
                                    .font(.caption2).foregroundStyle(.white.opacity(0.65))
                                Text("¥" + String(format: "%.2f", todayCounted))
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(todayOver ? Color(red: 1, green: 0.48, blue: 0.44) : .white)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(9)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                            .onTapGesture { showDailyLimit = true }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("本月收入")
                                    .font(.caption2).foregroundStyle(.white.opacity(0.65))
                                Text("+¥" + String(format: "%.2f", monthInc))
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(.mint)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(9)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                        }
                        if store.dailyLimit > 0 {
                            let rem = store.dailyLimit - todayCounted
                            HStack {
                                Text(todayOver
                                     ? String(format: "日常已超额 ¥%.2f（上限 ¥%.0f）", -rem, store.dailyLimit)
                                     : String(format: "日常剩余 ¥%.2f（上限 ¥%.0f）", max(0, rem), store.dailyLimit))
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(todayOver ? Color(red: 1, green: 0.65, blue: 0.62) : .white.opacity(0.84))
                                Spacer()
                                if todayPlan > 0.005 {
                                    Text(String(format: "另有计划 ¥%.0f", todayPlan))
                                        .font(.caption2)
                                        .foregroundStyle(Color(red: 0.68, green: 0.80, blue: 1.0))
                                }
                            }
                            .onTapGesture { showDailyLimit = true }
                        }
                    }
                    .padding(16)
                    .background(
                        LinearGradient(colors: [Color(red: 0.08, green: 0.085, blue: 0.095), Color(red: 0.02, green: 0.02, blue: 0.025)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                    )
                    .listRowInsets(EdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14))
                    .listRowBackground(Color.clear)
                }

                if !store.plans.isEmpty {
                    Section {
                        ForEach(store.plans) { plan in
                            let spent = store.monthlySpent(for: plan.id)
                            let over = spent > plan.monthlyBudget + 0.005
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("\(plan.icon) \(plan.name)").font(.subheadline.weight(.semibold))
                                    if plan.excludeDailyLimit {
                                        Text("免计日限")
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.blue)
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.12), in: Capsule())
                                    }
                                    Spacer()
                                    Text(String(format: "¥%.0f / ¥%.0f", spent, plan.monthlyBudget))
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(over ? .red : .secondary)
                                }
                                ProgressView(value: min(spent, plan.monthlyBudget), total: max(1, plan.monthlyBudget))
                                    .tint(over ? .red : .blue)
                            }
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                            .onTapGesture { showPlans = true }
                        }
                    } header: {
                        HStack {
                            Text("本月专项计划")
                            Spacer()
                            Button("管理") { showPlans = true }.font(.caption)
                        }
                    }
                }

                Section("近期明细") {
                    if store.records.isEmpty {
                        VStack(spacing: 10) {
                            Text("还没有记账记录").font(.headline)
                            Text("点右上角「+」手动记账，或用快捷指令呼出黑曜石卡片")
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 32)
                    } else {
                        ForEach(store.records) { rec in
                            let cat = store.category(byId: rec.categoryId)
                            let plan = store.plan(byId: rec.planId)
                            let isOver = cal.isDateInToday(rec.occurredAt) && todayOverIds.contains(rec.id)
                            HStack(spacing: 12) {
                                Text(cat?.icon ?? "✨")
                                    .font(.title2)
                                    .frame(width: 42, height: 42)
                                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 5) {
                                        Text(rec.note.isEmpty ? (cat?.name ?? "其他") : rec.note).font(.headline)
                                        if let plan {
                                            Text("\(plan.icon) \(plan.name)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.blue)
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Color.blue.opacity(0.12), in: Capsule())
                                        }
                                        if isOver {
                                            Text("超额")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(.red)
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Color.red.opacity(0.12), in: Capsule())
                                        }
                                    }
                                    Text("\(rec.merchant) · \(rec.paymentKind)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text((rec.entryType == .income ? "+¥" : "-¥") + String(format: "%.2f", rec.amount))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(rec.entryType == .income ? Color.teal : isOver ? Color.red : Color.primary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("轻记")
            .toolbar {
                Button { showManual = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            }
        }
    }
}

struct CalendarTabView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var selectedDate = Date()

    var body: some View {
        let cal = Calendar.current
        let dayRecords = store.records.filter { cal.isDate($0.occurredAt, inSameDayAs: selectedDate) }
        let exp = dayRecords.filter { $0.entryType == .expense }.reduce(0) { $0 + $1.amount }
        let counted = store.dailyCountedExpense(on: selectedDate)
        let planExcl = store.planExcludedExpense(on: selectedDate)
        let inc = dayRecords.filter { $0.entryType == .income }.reduce(0) { $0 + $1.amount }
        let dayOver = store.dailyLimit > 0 && counted > store.dailyLimit + 0.005
        let overIds = store.overDailyLimitRecordIds(on: selectedDate)

        NavigationStack {
            VStack(spacing: 12) {
                DatePicker("选择日期", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding(.horizontal)
                HStack {
                    Text("当日支 ¥\(String(format: "%.2f", exp))")
                        .foregroundStyle(dayOver ? .red : .primary)
                    if planExcl > 0.005 {
                        Text("含计划 ¥\(String(format: "%.0f", planExcl))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                    Spacer()
                    Text("收 +¥\(String(format: "%.2f", inc))").foregroundStyle(.teal)
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal)
                List(dayRecords) { rec in
                    let isOver = overIds.contains(rec.id)
                    let plan = store.plan(byId: rec.planId)
                    HStack {
                        Text(store.category(byId: rec.categoryId)?.icon ?? "✨")
                        Text(rec.note.isEmpty ? rec.merchant : rec.note)
                        if let plan {
                            Text("\(plan.icon) \(plan.name)").font(.caption2).foregroundStyle(.blue)
                        }
                        Spacer()
                        Text((rec.entryType == .income ? "+¥" : "-¥") + String(format: "%.2f", rec.amount))
                            .monospacedDigit()
                            .foregroundStyle(rec.entryType == .income ? .teal : isOver ? .red : .primary)
                    }
                }
            }
            .navigationTitle("收支日历")
        }
    }
}

struct StatsTabView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var entryType: EntryType = .expense
    @State private var expandedCategoryId: String?

    var body: some View {
        let filtered = store.records.filter { $0.entryType == entryType }
        let grouped = Dictionary(grouping: filtered, by: \.categoryId)
        let sorted = grouped.map { ($0.key, $0.value.reduce(0) { $0 + $1.amount }, $0.value) }
            .sorted { $0.1 > $1.1 }
        let total = sorted.reduce(0) { $0 + $1.1 }
        NavigationStack {
            VStack {
                Picker("类型", selection: $entryType) {
                    Text("支出").tag(EntryType.expense)
                    Text("收入").tag(EntryType.income)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                List {
                    ForEach(sorted, id: \.0) { catId, sum, items in
                        let cat = store.category(byId: catId)
                        let pct = total > 0 ? Int((sum / total) * 100) : 0
                        VStack(alignment: .leading, spacing: 8) {
                            Button {
                                withAnimation { expandedCategoryId = expandedCategoryId == catId ? nil : catId }
                            } label: {
                                HStack {
                                    Text(cat?.icon ?? "✨")
                                    Text(cat?.name ?? "其他").font(.headline)
                                    Text("\(pct)%").font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Text("¥\(String(format: "%.2f", sum))").bold().monospacedDigit()
                                }
                            }
                            .buttonStyle(.plain)
                            if expandedCategoryId == catId {
                                ForEach(items) { rec in
                                    let plan = store.plan(byId: rec.planId)
                                    HStack {
                                        Text(rec.note.isEmpty ? rec.merchant : rec.note)
                                            .font(.subheadline).foregroundStyle(.secondary)
                                        if let plan {
                                            Text("\(plan.icon) \(plan.name)").font(.caption2).foregroundStyle(.blue)
                                        }
                                        Spacer()
                                        Text("¥\(String(format: "%.2f", rec.amount))")
                                            .font(.subheadline.monospacedDigit())
                                    }
                                    .padding(.leading, 28)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("分类统计")
        }
    }
}

struct ShortcutsSetupView: View {
    @EnvironmentObject var store: LedgerStore
    @Binding var showPlans: Bool
    @Binding var showDailyLimit: Bool
    @State private var testInput = "支付宝碰一下支付成功\n当当网\n-128.00\n已优惠 ¥5.00\n完成"

    var body: some View {
        NavigationStack {
            Form {
                Section("预算与计划") {
                    Button { showDailyLimit = true } label: {
                        HStack {
                            Text("🎯 每日花销上限")
                            Spacer()
                            Text(store.dailyLimit > 0 ? "¥\(Int(store.dailyLimit))/天" : "未设置")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button { showPlans = true } label: {
                        HStack {
                            Text("📌 专项计划预算（买书 / AI）")
                            Spacer()
                            Text(store.plans.isEmpty ? "去添加" : "\(store.plans.count) 项")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section("iOS 快捷指令自动记账（30 秒配置）") {
                    Text("1. 打开系统「快捷指令」→ 新建指令：截屏 → 从图像中提取文本 → 运行「轻记：自动识别并记账」")
                    Text("2. 前往 设置 › 辅助功能 › 触控 › 轻点背面 › 轻点两下 → 绑定该快捷指令")
                    Text("3. 付款后轻敲手机背面两下，立刻弹出黑曜石记账卡并自动匹配专项计划")
                }
                Section("立即体验卡片识别") {
                    TextEditor(text: $testInput).frame(height: 88)
                    Button("解析并弹出黑曜石记账卡") {
                        if let parsed = PaymentTextParser.parse(testInput) {
                            store.pendingCapture = parsed
                        }
                    }
                }
            }
            .navigationTitle("设置与自动记账")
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
                    TextField("例如 100（留空关闭）", text: $inputText)
                        .keyboardType(.decimalPad)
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
                    Button("保存") {
                        store.setDailyLimit(Double(inputText) ?? 0)
                        dismiss()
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
        NavigationStack {
            List {
                let existingNames = Set(store.plans.map(\.name))
                let templates = BudgetPlan.presets.filter { !existingNames.contains($0.name) }
                if !templates.isEmpty {
                    Section("一键推荐模板") {
                        ForEach(templates) { tpl in
                            Button {
                                store.savePlan(BudgetPlan(
                                    name: tpl.name, icon: tpl.icon, monthlyBudget: tpl.monthlyBudget,
                                    excludeDailyLimit: true, keywords: tpl.keywords, accentIndex: tpl.accentIndex
                                ))
                            } label: {
                                HStack {
                                    Text("\(tpl.icon) \(tpl.name)")
                                    Spacer()
                                    Text("¥\(Int(tpl.monthlyBudget))/月 · 添加")
                                        .font(.caption).foregroundStyle(.blue)
                                }
                            }
                        }
                    }
                }
                Section("我的专项计划") {
                    if store.plans.isEmpty {
                        Text("点击上方模板或右上角「+」新建买书、AI 等专项预算")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        ForEach(store.plans) { plan in
                            let spent = store.monthlySpent(for: plan.id)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("\(plan.icon) \(plan.name)").font(.headline)
                                    if plan.excludeDailyLimit {
                                        Text("免计日限").font(.caption2).foregroundStyle(.blue)
                                    }
                                    Spacer()
                                    Text(String(format: "¥%.0f / ¥%.0f", spent, plan.monthlyBudget))
                                        .font(.subheadline.monospacedDigit())
                                }
                                if !plan.keywords.isEmpty {
                                    Text("自动匹配：\(plan.keywords)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editingPlan = plan; showEditor = true }
                        }
                        .onDelete { offsets in
                            for idx in offsets { store.deletePlan(id: store.plans[idx].id) }
                        }
                    }
                }
            }
            .navigationTitle("专项计划预算")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { editingPlan = nil; showEditor = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showEditor) {
                PlanEditorSheet(existing: editingPlan).environmentObject(store)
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
    @State private var budgetText = "300"
    @State private var excludeDaily = true
    @State private var keywords = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("计划名称（如 买书 / AI 工具）", text: $name)
                TextField("图标 Emoji（如 📚 / 🤖）", text: $icon)
                TextField("本月预算（元）", text: $budgetText).keyboardType(.decimalPad)
                Toggle("不计入每日花销上限", isOn: $excludeDaily)
                TextField("自动归属关键词（逗号分隔）", text: $keywords)
            }
            .navigationTitle(existing == nil ? "新建专项计划" : "编辑专项计划")
            .onAppear {
                if let p = existing {
                    name = p.name; icon = p.icon
                    budgetText = String(format: "%.0f", p.monthlyBudget)
                    excludeDaily = p.excludeDailyLimit; keywords = p.keywords
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        guard !name.trimmingCharacters(in: .whitespaces).isEmpty,
                              let b = Double(budgetText), b > 0 else { return }
                        store.savePlan(BudgetPlan(
                            id: existing?.id ?? UUID().uuidString,
                            name: name.trimmingCharacters(in: .whitespaces),
                            icon: icon.isEmpty ? "📌" : icon,
                            monthlyBudget: b,
                            excludeDailyLimit: excludeDaily,
                            keywords: keywords,
                            accentIndex: existing?.accentIndex ?? store.plans.count
                        ))
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
            }
        }
    }
}

struct ManualQuickSheet: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    @State private var amountText = ""
    @State private var note = ""
    @State private var entryType: EntryType = .expense
    @State private var categoryId = "exp_food"
    @State private var selectedPlanId: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Picker("方向", selection: $entryType) {
                    Text("支出").tag(EntryType.expense)
                    Text("收入").tag(EntryType.income)
                }.pickerStyle(.segmented)
                TextField("金额", text: $amountText).keyboardType(.decimalPad)
                TextField("备注", text: $note)
                Picker("分类", selection: $categoryId) {
                    ForEach(store.categories(for: entryType)) { cat in
                        Text("\(cat.icon) \(cat.name)").tag(cat.id)
                    }
                }
                if entryType == .expense && !store.plans.isEmpty {
                    Picker("专项计划", selection: $selectedPlanId) {
                        Text("日常花销").tag(Optional<String>.none)
                        ForEach(store.plans) { plan in
                            Text("\(plan.icon) \(plan.name)\(plan.excludeDailyLimit ? "（免计日限）" : "")")
                                .tag(Optional(plan.id))
                        }
                    }
                }
            }
            .navigationTitle("记一笔")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let val = Double(amountText), val > 0 {
                            store.addRecord(amount: val, merchant: "手动记账", note: note,
                                            categoryId: categoryId, paymentKind: "手动",
                                            entryType: entryType,
                                            planId: entryType == .expense ? selectedPlanId : nil)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
