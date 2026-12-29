import AppIntents
import Foundation

/// Native iOS 16+ AppIntent for Apple Shortcuts ("轻点背面 -> 截屏 -> 识别文字 -> 轻记自动记账").
@available(iOS 16.0, *)
struct QuickCapturePaymentIntent: AppIntent {
    static var title: LocalizedStringResource = "轻记：自动识别并记账"
    static var description = IntentDescription("解析微信/支付宝/外卖/电商/银行支付截图或短信文字，自动过滤非支付与相册截图，一键打开黑曜石记账卡并匹配专项计划。")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "支付文字或截图识别结果")
    var capturedText: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let payment = PaymentTextParser.parse(capturedText) else {
            return .result(dialog: "未检测到已完成的收付款记录（已自动过滤非支付或相册截图）")
        }
        let encoded = capturedText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "lightledger://quick-add?text=\(encoded)") {
            NotificationCenter.default.post(name: .lightLedgerShortcutCapture, object: url)
        }
        let sign = payment.entryType == .income ? "+¥" : "¥"
        return .result(dialog: "已识别 \(payment.merchant) \(sign)\(String(format: "%.2f", payment.amount))，请在轻记卡片中点选分类")
    }
}

extension Notification.Name {
    static let lightLedgerShortcutCapture = Notification.Name("com.lightledger.ios.shortcutCapture")
}
