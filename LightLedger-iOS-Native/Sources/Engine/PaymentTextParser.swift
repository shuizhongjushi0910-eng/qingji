import Foundation

public enum EntryType: String, Codable, CaseIterable, Sendable {
    case expense
    case income
}

public struct ParsedPayment: Equatable, Sendable {
    public let amount: Double
    public let merchant: String
    public let paymentKind: String
    public let entryType: EntryType
    public let suggestedNote: String
    public let rawText: String
}

/// 1:1 Swift port of LightLedger's Android payment, red-packet, takeout, e-commerce,
/// bank-card, and anti-screenshot recognition engine (for iOS Shortcuts OCR & AppIntents).
public enum PaymentTextParser {
    private static let strongViewerChrome = [
        "查看原图", "保存图片", "保存到相册", "识别图中二维码", "长截屏", "区域截屏",
        "滚动截屏", "图片详情", "图片编辑", "编辑图片", "设为壁纸", "最近删除",
        "涂鸦", "马赛克", "截图编辑", "发送原图", "下载原图"
    ]
    private static let pairViewerTokens = [
        "原图", "转发", "收藏", "裁剪", "旋转", "滤镜", "删除", "分享",
        "美图", "截屏", "截图", "提取文字", "搜一搜", "发送到朋友", "相册"
    ]
    private static let blockedKeywords = [
        "支付失败", "付款失败", "转账失败", "交易失败", "扣款失败", "余额不足",
        "支付取消", "付款取消", "转账取消", "订单取消", "支付超时",
        "验证码", "校验码", "动态码", "动态密码", "请勿泄露", "切勿告知",
        "还款提醒", "账单日", "最低还款", "即将扣款", "预计扣款", "额度升级", "借款额度"
    ]
    private static let historyKeywords = [
        "全部账单", "账单列表", "历史账单", "交易记录", "交易明细", "消费记录",
        "全部订单", "我的订单", "历史订单", "购物车", "商品详情", "加入购物车", "立即购买"
    ]
    private static let prepayKeywords = [
        "确认支付", "确认付款", "确认转账", "请输入支付密码", "支付密码", "输入密码",
        "验证指纹", "指纹支付", "面容支付", "立即支付", "立即付款", "去支付", "去付款",
        "待支付", "待付款", "待你确认收款", "待您确认收款", "塞钱进红包"
    ]
    private static let bankNames = [
        "工商银行", "建设银行", "农业银行", "中国银行", "招商银行", "交通银行",
        "邮储银行", "平安银行", "中信银行", "浦发银行", "兴业银行", "民生银行",
        "光大银行", "广发银行", "华夏银行", "北京银行", "上海银行", "宁波银行",
        "江苏银行", "杭州银行", "微众银行", "网商银行", "云闪付"
    ]

    public static func looksLikeScreenshotOrViewer(_ text: String) -> Bool {
        if strongViewerChrome.contains(where: { text.contains($0) }) { return true }
        let pairHits = pairViewerTokens.filter { text.contains($0) }.count
        return pairHits >= 2
    }

    public static func stripRiskBanner(_ text: String) -> String {
        let bannerSet: Set<String> = [
            "支付环境有风险", "正在通过无障碍服务控制设备", "去处理", "忽略风险", "安全键盘"
        ]
        return text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .filter { !bannerSet.contains($0.trimmingCharacters(in: .whitespaces)) }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func parse(_ rawInput: String) -> ParsedPayment? {
        guard !rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        if looksLikeScreenshotOrViewer(rawInput) { return nil }
        let text = stripRiskBanner(rawInput)
        if text.isEmpty { return nil }
        if blockedKeywords.contains(where: { text.contains($0) }) { return nil }
        if historyKeywords.contains(where: { text.contains($0) }) { return nil }

        // Outgoing WeChat transfer completion ("待王冲确认收款 ¥ 6.66 完成")
        let outgoingAwaitingRecipient = extractOutgoingAwaitingRecipient(text)
        let isOutgoingAwaiting = outgoingAwaitingRecipient != nil

        // Incoming awaiting self ("待你确认收款" / bare "确认收款") must not record yet
        let sanitizedUsage = text
            .replacingOccurrences(of: "可直接消费", with: "")
            .replacingOccurrences(of: "可直接提现", with: "")
            .replacingOccurrences(of: "可用于消费", with: "")
            .replacingOccurrences(of: "可用于发红包", with: "")

        let isConfirmedIncome = !isOutgoingAwaiting && hasConfirmedIncomeSignal(sanitizedUsage)
        if !isOutgoingAwaiting && !isConfirmedIncome {
            if text.contains("确认收款") || text.contains("待领取") || text.contains("待收款") {
                return nil
            }
        }

        let hasStrongExpense = isOutgoingAwaiting || matches(
            sanitizedUsage,
            "支付成功|付款成功|转账成功|交易成功|扣款成功|自动扣款成功|支付完成|付款完成|转账完成|已支付|已付款|已转账|汇款成功|跨行转账|转账支出|支出人民币|消费人民币|出票成功|红包已发送|红包已发出|已发出红包"
        )
        let hasBankContext = matches(text, "银行|储蓄卡|信用卡|银行卡|尾号|账户|银联|云闪付")
        let hasBankDebit = hasBankContext && matches(sanitizedUsage, "消费|支出|扣款|转出|转账|汇款|快捷支付|刷卡|还款")
        let hasBankIncome = hasBankContext && matches(sanitizedUsage, "转入|入账|收入|代发工资|工资|汇入|收款到账")

        if !hasStrongExpense && !isConfirmedIncome && !hasBankDebit && !hasBankIncome {
            return nil
        }
        if !hasStrongExpense && !isConfirmedIncome && prepayKeywords.contains(where: { text.contains($0) }) {
            return nil
        }

        guard let amount = extractAmount(text), amount > 0, amount <= 100_000_000 else { return nil }

        let entryType: EntryType = (isConfirmedIncome || (hasBankIncome && !hasBankDebit && !hasStrongExpense))
            ? .income : .expense
        let merchant = extractCounterparty(text, outgoingAwaiting: outgoingAwaitingRecipient, entryType: entryType)
        let paymentKind = inferKind(text, entryType: entryType, hasBankContext: hasBankContext, isOutgoingAwaiting: isOutgoingAwaiting)
        let note = extractNote(text, merchant: merchant)

        return ParsedPayment(
            amount: amount,
            merchant: merchant,
            paymentKind: paymentKind,
            entryType: entryType,
            suggestedNote: note,
            rawText: text
        )
    }

    private static func hasConfirmedIncomeSignal(_ text: String) -> Bool {
        if matches(text, "消费|支出|扣款|转出|实付|转账给|转给|付款给|支付给|发出红包")
            && !matches(text, "向你转账|向您转账|转给你|转账给你") {
            return false
        }
        if matches(text, "收款成功|收钱成功|收款到账|到账成功|已到账|已收款|已收钱|收入到账|退款到账|代发工资|他行转入|跨行转入") {
            return true
        }
        let credited = matches(text, "已存入零钱|已存入余额|已存入余额宝|红包已领取")
        return credited && matches(text, "红包|转账|收款|收钱") && !matches(text, "充值|提现")
    }

    private static func extractOutgoingAwaitingRecipient(_ text: String) -> String? {
        let pattern = "(?:待|等待)(?!你|您|确认|收款|收钱|领取|支付|付款|商家)([^\\s，,。；;：:¥￥]{1,32}?)(?:确认收款|确认收钱|收款)"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        let target = String(text[range]).trimmingCharacters(in: .whitespaces)
        if target.isEmpty || target.hasPrefix("你") || target.hasPrefix("您") { return nil }
        return target
    }

    private static func extractAmount(_ text: String) -> Double? {
        let filteredLines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
            .filter { !matches($0, "已优惠|优惠|立减|满减|抵扣|红包抵|省了|最高|余额|限额") }
            .joined(separator: "\n")
        let candidate = filteredLines.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? text : filteredLines
        let number = "((?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)(?:\\.[0-9]{1,2})?)"
        let patterns = [
            "(?:实付款|实付金额|实际支付|实际付款|实付|实际扣款)\\s*[:：]?\\s*(?:人民币)?\\s*[¥￥]?\\s*" + number,
            "(?:转账金额|汇款金额|支付金额|付款金额|扣款金额|消费金额|入账金额|到账金额|金额)\\s*[:：]?\\s*(?:人民币)?\\s*[¥￥]?\\s*" + number,
            "(?m)^\\s*[-−+＋]?[¥￥]?\\s*((?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)\\.[0-9]{2})\\s*$",
            "[¥￥]\\s*" + number,
            number + "\\s*元"
        ]
        for pattern in patterns {
            if let value = firstGroup(candidate, pattern) {
                let normalized = value.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "，", with: "")
                if let parsed = Double(normalized), parsed.isFinite, parsed > 0 {
                    return parsed
                }
            }
        }
        return nil
    }

    private static func extractCounterparty(_ text: String, outgoingAwaiting: String?, entryType: EntryType) -> String {
        if entryType == .expense, let target = outgoingAwaiting,
           !["对方", "朋友", "好友"].contains(target) {
            return target
        }
        if entryType == .income {
            if let sender = firstGroup(text, "(?m)^\\s*([^\\n]{1,32}?)的红包\\s*$") { return sender }
            if let sender = firstGroup(text, "(?:付款方|付款人|转账方|来自)\\s*[:：]\\s*([^\\n，,。；;]{1,40})") {
                return cleanCounterparty(sender)
            }
            if let sender = firstGroup(text, "(?m)^\\s*([^\\n，,。；;]{1,32}?)(?:向你|向您|转给你|转账给你)") {
                return cleanCounterparty(sender)
            }
        } else {
            if let shop = firstGroup(text, "(?:商家名称|商户名称|店铺名称|收款人|收款方|商家|商户)\\s*[:：]\\s*([^\\n，,。；;]{1,48})") {
                return cleanCounterparty(shop)
            }
            if let to = firstGroup(text, "(?:向|转账给|转给|付款给)\\s*([^\\n，,。；;¥￥]{1,32}?)(?:转账|付款|支付|\\s|[¥￥0-9]|$)") {
                return cleanCounterparty(to)
            }
            let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
                .components(separatedBy: "\n")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            for idx in 1..<lines.count {
                if matches(lines[idx], "^[-−+＋]?[¥￥]?\\s*(?:[0-9]{1,3}(?:[,，][0-9]{3})+|[0-9]+)\\.[0-9]{2}$") {
                    let prev = lines[idx - 1]
                    if prev.count >= 2 && prev.count <= 28
                        && !matches(prev, "支付成功|付款成功|完成|碰一下|支付宝|微信|优惠|立减|账单|详情") {
                        return prev
                    }
                }
            }
        }
        for bank in bankNames where text.contains(bank) { return bank }
        if text.contains("美团外卖") { return "美团外卖" }
        if text.contains("美团") { return "美团" }
        if text.contains("饿了么") { return "饿了么" }
        if text.contains("京东") { return "京东" }
        if text.contains("拼多多") { return "拼多多" }
        if text.contains("淘宝") { return "淘宝" }
        if text.contains("抖音") { return "抖音支付" }
        if text.contains("支付宝") { return "支付宝" }
        return entryType == .income ? "收款" : "微信支付"
    }

    private static func cleanCounterparty(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: "余额") {
            return String(trimmed[..<range.lowerBound]).trimmingCharacters(in: CharacterSet(charactersIn: " ，,。；;：:"))
        }
        return trimmed
    }

    private static func extractNote(_ text: String, merchant: String) -> String {
        let pattern = "(?:转账说明|备注|留言|商品名称|商品说明)\\s*[:：]\\s*([^\\n]{1,36})"
        guard let candidate = firstGroup(text, pattern) else { return "" }
        let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed == merchant ? "" : trimmed
    }

    private static func inferKind(_ text: String, entryType: EntryType, hasBankContext: Bool, isOutgoingAwaiting: Bool) -> String {
        if text.contains("退款") { return "退款" }
        if entryType == .income {
            if text.contains("工资") { return "工资入账" }
            if text.contains("红包") { return "红包收入" }
            if hasBankContext { return "银行卡转入" }
            if text.contains("转账") { return "转账收款" }
            return "收款"
        }
        if text.contains("红包") { return "红包" }
        if hasBankContext && matches(text, "转账|汇款|跨行") { return "银行卡转账" }
        if hasBankContext { return "银行卡支付" }
        if isOutgoingAwaiting || text.contains("转账") { return "转账" }
        if text.contains("京东支付") || text.contains("白条") { return "京东支付" }
        if text.contains("美团支付") || text.contains("月付") { return "美团支付" }
        if text.contains("多多支付") { return "多多支付" }
        return "购买"
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func firstGroup(_ text: String, _ pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
}
