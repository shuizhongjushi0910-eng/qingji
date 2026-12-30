import Foundation
import SwiftUI

public struct LedgerCategory: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var icon: String
    public var entryType: EntryType
}

/// Independent monthly special budget plan (e.g., "买书 ¥300", "AI 工具 ¥200").
/// When `excludeDailyLimit` is true, expenses assigned to this plan do not count toward
/// the daily spending cap and are evaluated solely against this plan's monthly budget.
public struct BudgetPlan: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var icon: String
    public var monthlyBudget: Double
    public var excludeDailyLimit: Bool
    public var keywords: String
    public var accentIndex: Int

    public init(id: String = UUID().uuidString, name: String, icon: String,
                monthlyBudget: Double, excludeDailyLimit: Bool = true,
                keywords: String = "", accentIndex: Int = 0) {
        self.id = id
        self.name = name
        self.icon = icon
        self.monthlyBudget = max(0.01, monthlyBudget)
        self.excludeDailyLimit = excludeDailyLimit
        self.keywords = keywords
        self.accentIndex = max(0, accentIndex)
    }

    public static let presets: [BudgetPlan] = [
        BudgetPlan(id: "preset_books", name: "买书", icon: "📚", monthlyBudget: 300,
                   excludeDailyLimit: true, keywords: "书,图书,当当,微信读书,得到,书店,多抓鱼,Kindle", accentIndex: 0),
        BudgetPlan(id: "preset_ai", name: "AI 工具", icon: "🤖", monthlyBudget: 200,
                   excludeDailyLimit: true, keywords: "AI,OpenAI,ChatGPT,Claude,Cursor,DeepSeek,Kimi,豆包,通义,Copilot,API", accentIndex: 1),
        BudgetPlan(id: "preset_travel", name: "旅行出行", icon: "✈️", monthlyBudget: 1000,
                   excludeDailyLimit: true, keywords: "机票,酒店,民宿,携程,飞猪,去哪儿,12306,景区,门票", accentIndex: 2),
        BudgetPlan(id: "preset_fitness", name: "健身提升", icon: "🏋️", monthlyBudget: 500,
                   excludeDailyLimit: true, keywords: "健身,游泳,羽毛球,瑜伽,课程,培训,私教", accentIndex: 3)
    ]
}

public struct TransactionRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var amount: Double
    public var merchant: String
    public var note: String
    public var categoryId: String
    public var occurredAt: Date
    public var paymentKind: String
    public var entryType: EntryType
    public var planId: String?

    public init(id: UUID = UUID(), amount: Double, merchant: String, note: String,
                categoryId: String, occurredAt: Date = Date(),
                paymentKind: String, entryType: EntryType, planId: String? = nil) {
        self.id = id
        self.amount = amount
        self.merchant = merchant
        self.note = note
        self.categoryId = categoryId
        self.occurredAt = occurredAt
        self.paymentKind = paymentKind
        self.entryType = entryType
        self.planId = entryType == .income ? nil : planId
    }
}

public enum BudgetPlanMatcher {
    public static func match(plans: [BudgetPlan], merchant: String, note: String, categoryName: String) -> BudgetPlan? {
        let haystack = "\(merchant) \(note) \(categoryName)".lowercased()
        guard !haystack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var best: BudgetPlan?
        var bestScore = 0
        let separators = CharacterSet(charactersIn: ",，、;；| \t\n")
        for plan in plans {
            var score = 0
            for raw in plan.keywords.components(separatedBy: separators) {
                let token = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !token.isEmpty else { continue }
                if containsToken(haystack, token) {
                    score = max(score, token.count * 10 + 20)
                }
            }
            let pname = plan.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if pname.count >= 2 && containsToken(haystack, pname) {
                score = max(score, pname.count * 10 + 10)
            }
            if score > bestScore {
                bestScore = score
                best = plan
            }
        }
        return best
    }

    private static func containsToken(_ haystack: String, _ token: String) -> Bool {
        let asciiAlnum = token.unicodeScalars.allSatisfy { ($0.value >= 97 && $0.value <= 122) || ($0.value >= 48 && $0.value <= 57) }
        if asciiAlnum && token.count <= 3 {
            let pattern = "(?<![A-Za-z])" + NSRegularExpression.escapedPattern(for: token) + "(?![A-Za-z])"
            return haystack.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        return haystack.contains(token)
    }

    public static func normalizeName(_ name: String) -> String {
        let collapsed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return collapsed.lowercased()
    }

    public static func findDuplicateByName(in plans: [BudgetPlan], candidate: String, excludingId: String? = nil) -> BudgetPlan? {
        let norm = normalizeName(candidate)
        guard !norm.isEmpty else { return nil }
        return plans.first { p in
            if let ex = excludingId, p.id == ex { return false }
            return normalizeName(p.name) == norm
        }
    }

    public static func mergeKeywords(_ existing: String, _ incoming: String) -> String {
        let separators = CharacterSet(charactersIn: ",，、;；| \t\n")
        var ordered: [String] = []
        var seen = Set<String>()
        for src in [existing, incoming] {
            for raw in src.components(separatedBy: separators) {
                let tok = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !tok.isEmpty else { continue }
                let key = tok.lowercased()
                if seen.insert(key).inserted {
                    ordered.append(tok)
                }
            }
        }
        return ordered.joined(separator: ",")
    }

    public static func findOverlappingKeywords(in plans: [BudgetPlan], candidateKeywords: String, excludingId: String? = nil) -> [String] {
        let separators = CharacterSet(charactersIn: ",，、;；| \t\n")
        var ownerByToken: [String: String] = [:]
        for p in plans {
            if let ex = excludingId, p.id == ex { continue }
            for raw in p.keywords.components(separatedBy: separators) {
                let tok = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !tok.isEmpty && ownerByToken[tok] == nil {
                    ownerByToken[tok] = p.name
                }
            }
        }
        var overlaps: [String] = []
        var reported = Set<String>()
        for raw in candidateKeywords.components(separatedBy: separators) {
            let tok = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tok.isEmpty else { continue }
            let key = tok.lowercased()
            if let owner = ownerByToken[key], reported.insert(key).inserted {
                overlaps.append("\(tok)（已在「\(owner)」）")
            }
        }
        return overlaps
    }
}

public struct IconCatalogGroup: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let icons: [String]
}

public enum IconCatalog {
    public static let groups: [IconCatalogGroup] = [
        IconCatalogGroup(id: "study", title: "学习成长", icons: ["📚","🎓","✏️","📖","📕","📓","📝","🖊️","🗂️","🔬","🔭","🏫","📘","📙","🗓️","✂️","🏛️","📜"]),
        IconCatalogGroup(id: "tech", title: "数码办公", icons: ["🤖","💻","📱","🖥️","🎧","📷","📸","🎥","🎙️","🔊","🔋","📡","☁️","🔐","📎","📌","📁","🧮","🖨️","⌨️","🖱️"]),
        IconCatalogGroup(id: "food", title: "餐饮", icons: ["☕","🍜","🍚","🍔","🍕","🥐","🍺","🍰","🥬","🍱","🍛","🍲","🍣","🍤","🍞","🍳","🍗","🥩","🥟","🥡","🦞"]),
        IconCatalogGroup(id: "drink", title: "饮品果蔬", icons: ["🧋","🧃","🍹","🍸","🥂","🍧","🍨","🧁","🍫","🍬","🍿","🍓","🍒","🍑","🥭","🍇","🍉","🥑","🍅"]),
        IconCatalogGroup(id: "shop", title: "购物", icons: ["🛍️","🛒","👕","👟","💄","💍","👖","👗","🧥","👠","👜","🎒","🕶️","⌚","📺","👑","☂️","👛"]),
        IconCatalogGroup(id: "beauty", title: "美妆个护", icons: ["💅","💇","💆","🧴","🧼","🪒","🪥","🪞","🫧","💈","🎀","🧺","👓"]),
        IconCatalogGroup(id: "trans", title: "交通", icons: ["🚕","🚇","🚌","🚄","✈️","🚲","⛽","🅿️","🚗","🛵","🚢","🚧","🏍️","🚚"]),
        IconCatalogGroup(id: "travel", title: "旅行度假", icons: ["🧳","🗺️","🧭","🏖️","🏝️","🏔️","🏕️","⛺","🗼","🏰","🎡","🎢","⛲","🌅","🛳️","🛂","🎟️","🛎️"]),
        IconCatalogGroup(id: "home", title: "居家", icons: ["🏠","🏨","💡","💧","🔥","🛋️","🔧","🧹","🔑","🏡","🛏️","🚿","🖼️","📦","🛠️","🪴","🧸","⏰","❄️"]),
        IconCatalogGroup(id: "health", title: "健康医疗", icons: ["💊","🏥","🩺","🦷","🍼","💉","🌡️","⚕️","🥗","🚑","🩹","🩻","🌿","🧠"]),
        IconCatalogGroup(id: "sport", title: "运动健身", icons: ["🏋️","🧘","💪","🏃","🏊","🚴","⚽","🏀","🏸","🎾","🏓","🎳","🥊","🎿","🏂","🏄","⛳","🧗","🏅"]),
        IconCatalogGroup(id: "fun", title: "休闲娱乐", icons: ["🎬","🎮","🎵","🏆","🎯","🎤","🎸","🎹","🎭","🎨","🎲","🕹️","🎰","🧩","🎆","🪄","🎼"]),
        IconCatalogGroup(id: "social", title: "社交人情", icons: ["🎁","🧧","❤️","🎂","🎈","💌","🌹","💐","💒","🎉","🫶","🙏","🤝","🍻","💝","🫂"]),
        IconCatalogGroup(id: "life", title: "萌宠生活", icons: ["🐾","🐶","🐱","🐟","🐰","🐢","🦴","👶","👪","🌸","✨","📬","📞","📶","🍀","🌈","⚡","🔔"]),
        IconCatalogGroup(id: "money", title: "收入理财", icons: ["💰","💵","💳","🏦","📈","💼","↙","↩️","💎","🪙","🧾","🛡️","🚀","🌟","✍️","🔄","🥇"])
    ]
}

@MainActor
public final class LedgerStore: ObservableObject {
    @Published public var categories: [LedgerCategory] = []
    @Published public var records: [TransactionRecord] = []
    @Published public var plans: [BudgetPlan] = []
    @Published public var dailyLimit: Double = 0
    @Published public var monthlyBudget: Double = 0
    @Published public var pendingCapture: ParsedPayment?
    @Published public var showingSuccessIsland: Bool = false

    private let saveURL: URL

    public init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.saveURL = dir.appendingPathComponent("lightledger_ios_v1.json")
        load()
        if categories.isEmpty { seedDefaults() }
    }

    public func categories(for type: EntryType) -> [LedgerCategory] {
        categories.filter { $0.entryType == type }
    }

    public func category(byId id: String) -> LedgerCategory? {
        categories.first { $0.id == id }
    }

    public func plan(byId id: String?) -> BudgetPlan? {
        guard let id, !id.isEmpty else { return nil }
        return plans.first { $0.id == id }
    }

    public func isExcludedFromDailyLimit(_ rec: TransactionRecord) -> Bool {
        guard rec.entryType == .expense, let p = plan(byId: rec.planId) else { return false }
        return p.excludeDailyLimit
    }

    public func dailyCountedExpense(on date: Date) -> Double {
        let cal = Calendar.current
        return records
            .filter { $0.entryType == .expense && cal.isDate($0.occurredAt, inSameDayAs: date) && !isExcludedFromDailyLimit($0) }
            .reduce(0) { $0 + $1.amount }
    }

    public func planExcludedExpense(on date: Date) -> Double {
        let cal = Calendar.current
        return records
            .filter { $0.entryType == .expense && cal.isDate($0.occurredAt, inSameDayAs: date) && isExcludedFromDailyLimit($0) }
            .reduce(0) { $0 + $1.amount }
    }

    public func overDailyLimitRecordIds(on date: Date) -> Set<UUID> {
        guard dailyLimit > 0 else { return [] }
        let cal = Calendar.current
        let dayExp = records
            .filter { $0.entryType == .expense && cal.isDate($0.occurredAt, inSameDayAs: date) && !isExcludedFromDailyLimit($0) }
            .sorted { $0.occurredAt < $1.occurredAt }
        var acc = 0.0
        var flagged = Set<UUID>()
        for rec in dayExp {
            acc += rec.amount
            if acc > dailyLimit + 0.005 { flagged.insert(rec.id) }
        }
        return flagged
    }

    public func monthlySpent(for planId: String, referenceDate: Date = Date()) -> Double {
        let cal = Calendar.current
        return records
            .filter { $0.entryType == .expense && $0.planId == planId && cal.isDate($0.occurredAt, equalTo: referenceDate, toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    public func matchPlan(merchant: String, note: String, categoryName: String) -> BudgetPlan? {
        BudgetPlanMatcher.match(plans: plans, merchant: merchant, note: note, categoryName: categoryName)
    }

    public func savePlan(_ plan: BudgetPlan) {
        if let idx = plans.firstIndex(where: { $0.id == plan.id }) {
            plans[idx] = plan
        } else {
            plans.append(plan)
        }
        persist()
    }

    public func deletePlan(id: String) {
        plans.removeAll { $0.id == id }
        for i in records.indices where records[i].planId == id {
            records[i].planId = nil
        }
        persist()
    }

    public func mergePlan(sourceId: String?, intoTargetId targetId: String,
                          icon: String, monthlyBudget: Double,
                          excludeDailyLimit: Bool, mergedKeywords: String, accentIndex: Int) {
        guard let targetIdx = plans.firstIndex(where: { $0.id == targetId }) else { return }
        if let src = sourceId, src != targetId {
            for i in records.indices where records[i].planId == src {
                records[i].planId = targetId
            }
            plans.removeAll { $0.id == src }
        }
        guard let idx = plans.firstIndex(where: { $0.id == targetId }) else { return }
        let safeIcon = icon.trimmingCharacters(in: .whitespacesAndNewlines)
        plans[idx].icon = safeIcon.isEmpty ? "📌" : safeIcon
        plans[idx].monthlyBudget = max(0.01, monthlyBudget)
        plans[idx].excludeDailyLimit = excludeDailyLimit
        plans[idx].keywords = mergedKeywords.trimmingCharacters(in: .whitespacesAndNewlines)
        plans[idx].accentIndex = max(0, accentIndex)
        _ = targetIdx
        persist()
    }

    public func setDailyLimit(_ limit: Double) {
        dailyLimit = max(0, limit)
        persist()
    }

    public func setMonthlyBudget(_ budget: Double) {
        monthlyBudget = max(0, budget)
        persist()
    }

    public func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        persist()
    }

    public func updateRecord(id: UUID, amount: Double, merchant: String, note: String, occurredAt: Date, planId: String?) {
        guard let idx = records.firstIndex(where: { $0.id == id }) else { return }
        records[idx].amount = max(0.01, amount)
        records[idx].merchant = merchant
        records[idx].note = note
        records[idx].occurredAt = occurredAt
        records[idx].planId = records[idx].entryType == .income ? nil : planId
        persist()
    }

    public func triggerSuccessIsland() {
        showingSuccessIsland = true
    }

    public func guessCategoryId(for payment: ParsedPayment) -> String {
        let pool = categories(for: payment.entryType)
        let text = (payment.merchant + " " + payment.suggestedNote + " " + payment.paymentKind).lowercased()
        let preferredName: String
        if payment.entryType == .income {
            if payment.paymentKind.contains("红包") { preferredName = "红包" }
            else if payment.paymentKind.contains("工资") { preferredName = "工资" }
            else if payment.paymentKind.contains("退款") { preferredName = "退款" }
            else { preferredName = "收款" }
        } else if text.contains("美团") || text.contains("饿了么") || text.contains("咖啡") || text.contains("餐") || text.contains("老乡鸡") || text.contains("茶") {
            preferredName = "餐饮"
        } else if text.contains("滴滴") || text.contains("12306") || text.contains("携程") || text.contains("地铁") || text.contains("出行") {
            preferredName = "交通"
        } else if text.contains("书") || text.contains("当当") || text.contains("得到") || text.contains("课程") {
            preferredName = "学习"
        } else if text.contains("淘宝") || text.contains("京东") || text.contains("拼多多") || text.contains("得物") || text.contains("盒马") {
            preferredName = "购物"
        } else if payment.paymentKind.contains("红包") || payment.paymentKind.contains("转账") {
            preferredName = "人情"
        } else {
            preferredName = "餐饮"
        }
        return pool.first(where: { $0.name == preferredName })?.id ?? pool.first?.id ?? "exp_other"
    }

    public func addRecord(amount: Double, merchant: String, note: String,
                          categoryId: String, paymentKind: String, entryType: EntryType,
                          occurredAt: Date = Date(), planId: String? = nil) {
        let item = TransactionRecord(
            amount: amount, merchant: merchant, note: note,
            categoryId: categoryId, occurredAt: occurredAt,
            paymentKind: paymentKind, entryType: entryType, planId: planId
        )
        records.insert(item, at: 0)
        persist()
    }

    public func updateRecordPlan(recordId: UUID, planId: String?) {
        if let idx = records.firstIndex(where: { $0.id == recordId }) {
            records[idx].planId = records[idx].entryType == .income ? nil : planId
            persist()
        }
    }

    public func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "lightledger" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if let rawText = components?.queryItems?.first(where: { $0.name == "text" })?.value,
           let parsed = PaymentTextParser.parse(rawText) {
            pendingCapture = parsed
            return
        }
        if let amountStr = components?.queryItems?.first(where: { $0.name == "amount" })?.value,
           let amount = Double(amountStr), amount > 0 {
            let merchant = components?.queryItems?.first(where: { $0.name == "merchant" })?.value ?? "快捷记账"
            let typeStr = components?.queryItems?.first(where: { $0.name == "type" })?.value ?? "expense"
            let note = components?.queryItems?.first(where: { $0.name == "note" })?.value ?? ""
            pendingCapture = ParsedPayment(
                amount: amount,
                merchant: merchant,
                paymentKind: "快捷指令",
                entryType: typeStr == "income" ? .income : .expense,
                suggestedNote: note,
                rawText: ""
            )
        }
    }

    private func seedDefaults() {
        categories = [
            LedgerCategory(id: "exp_food", name: "餐饮", icon: "☕", entryType: .expense),
            LedgerCategory(id: "exp_shop", name: "购物", icon: "🛍️", entryType: .expense),
            LedgerCategory(id: "exp_trans", name: "交通", icon: "🚕", entryType: .expense),
            LedgerCategory(id: "exp_fun", name: "娱乐", icon: "🎬", entryType: .expense),
            LedgerCategory(id: "exp_home", name: "居住", icon: "🏠", entryType: .expense),
            LedgerCategory(id: "exp_med", name: "医疗", icon: "💊", entryType: .expense),
            LedgerCategory(id: "exp_study", name: "学习", icon: "📚", entryType: .expense),
            LedgerCategory(id: "exp_gift", name: "人情", icon: "🧧", entryType: .expense),
            LedgerCategory(id: "exp_other", name: "其他", icon: "✨", entryType: .expense),
            LedgerCategory(id: "inc_receive", name: "收款", icon: "↙", entryType: .income),
            LedgerCategory(id: "inc_salary", name: "工资", icon: "💼", entryType: .income),
            LedgerCategory(id: "inc_packet", name: "红包", icon: "🧧", entryType: .income),
            LedgerCategory(id: "inc_refund", name: "退款", icon: "↩️", entryType: .income),
            LedgerCategory(id: "inc_invest", name: "收益", icon: "📈", entryType: .income)
        ]
        persist()
    }

    private struct Snapshot: Codable {
        let categories: [LedgerCategory]
        let records: [TransactionRecord]
        let plans: [BudgetPlan]?
        let dailyLimit: Double?
        let monthlyBudget: Double?
    }

    private func persist() {
        let snap = Snapshot(categories: categories, records: records, plans: plans, dailyLimit: dailyLimit, monthlyBudget: monthlyBudget)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: saveURL, options: .atomic)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        self.categories = snap.categories
        self.records = snap.records
        self.plans = snap.plans ?? []
        self.dailyLimit = snap.dailyLimit ?? 0
        self.monthlyBudget = snap.monthlyBudget ?? 0
    }
}
