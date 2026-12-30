import XCTest
@testable import LightLedger

final class PaymentTextParserTests: XCTestCase {
    func testWechatOutgoingTransferAwaitingRecipient() {
        let screen = "支付环境有风险\n正在通过无障碍服务控制设备\n去处理\n待王冲确认收款\n¥ 6.66\n完成"
        let result = PaymentTextParser.parse(screen)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.entryType, .expense)
        XCTAssertEqual(result?.amount ?? 0, 6.66, accuracy: 0.001)
        XCTAssertEqual(result?.merchant, "王冲")
        XCTAssertEqual(result?.paymentKind, "转账")
    }

    func testWechatIncomingRedPacketWithSpendableHint() {
        let screen = "张三的红包\n恭喜发财，大吉大利\n6.66\n元\n已存入零钱，可直接消费"
        let result = PaymentTextParser.parse(screen)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.entryType, .income)
        XCTAssertEqual(result?.amount ?? 0, 6.66, accuracy: 0.001)
        XCTAssertEqual(result?.merchant, "张三")
        XCTAssertEqual(result?.paymentKind, "红包收入")
    }

    func testTakeoutEcommerceAndBankSms() {
        let mt = PaymentTextParser.parse("美团外卖\n支付成功\n实付金额 ¥28.50\n商家名称：老乡鸡")
        XCTAssertEqual(mt?.amount ?? 0, 28.50, accuracy: 0.001)
        XCTAssertEqual(mt?.merchant, "老乡鸡")

        let jd = PaymentTextParser.parse("支付成功\n京东支付\n实付款 ¥199.00\n店铺名称：京东自营旗舰店")
        XCTAssertEqual(jd?.amount ?? 0, 199.00, accuracy: 0.001)
        XCTAssertEqual(jd?.paymentKind, "京东支付")

        let bankOut = PaymentTextParser.parse("【招商银行】您尾号8888储蓄卡跨行转账支出人民币500.00元，收款人：王冲，余额1200.00元。")
        XCTAssertEqual(bankOut?.entryType, .expense)
        XCTAssertEqual(bankOut?.amount ?? 0, 500.00, accuracy: 0.001)
        XCTAssertEqual(bankOut?.merchant, "王冲")
        XCTAssertEqual(bankOut?.paymentKind, "银行卡转账")

        let bankIn = PaymentTextParser.parse("【建设银行】您尾号5678账户代发工资入账人民币15000.00元。")
        XCTAssertEqual(bankIn?.entryType, .income)
        XCTAssertEqual(bankIn?.amount ?? 0, 15000.00, accuracy: 0.001)
        XCTAssertEqual(bankIn?.paymentKind, "工资入账")
    }

    func testBlocksScreenshotsUnclaimedAndOtp() {
        XCTAssertNil(PaymentTextParser.parse("支付成功\n¥88.00\n星巴克\n查看原图\n保存图片"))
        XCTAssertNil(PaymentTextParser.parse("微信转账\n待你确认收款\n¥ 6.66\n确认收款"))
        XCTAssertNil(PaymentTextParser.parse("【招商银行】验证码882341，您正在进行快捷支付¥500.00，请勿泄露。"))
        XCTAssertNil(PaymentTextParser.parse("商品详情\n¥199.00\n加入购物车\n立即购买"))
    }

    func testBudgetPlanMatcherAvoidsFalseAsciiCollisions() {
        let plans = BudgetPlan.presets
        XCTAssertEqual(BudgetPlanMatcher.match(plans: plans, merchant: "当当网", note: "系统设计书", categoryName: "学习")?.name, "买书")
        XCTAssertEqual(BudgetPlanMatcher.match(plans: plans, merchant: "OpenAI", note: "Plus 订阅", categoryName: "其他")?.name, "AI 工具")
        XCTAssertNil(BudgetPlanMatcher.match(plans: plans, merchant: "Alipay Merchant", note: "Daily lunch paid", categoryName: "餐饮"))
    }

    func testAlipayTapIgnoresDiscountLineAndExtractsMerchant() {
        let screen = "支付宝碰一下支付成功\n当当网\n-128.00\n已优惠 ¥5.00\n完成"
        let result = PaymentTextParser.parse(screen)
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.entryType, .expense)
        XCTAssertEqual(result?.amount ?? 0, 128.00, accuracy: 0.001)
        XCTAssertEqual(result?.merchant, "当当网")
    }

    func testEarconSynthesizerProducesZeroEdgedCrystalWaveforms() {
        let sel = LedgerEarconSynth.selection(index: 0)
        let sw = LedgerEarconSynth.typeSwitch(income: true)
        let comp = LedgerEarconSynth.completion()
        XCTAssertEqual(sel.count, Int((0.115 * 44_100).rounded()))
        XCTAssertEqual(sw.count, Int((0.220 * 44_100).rounded()))
        XCTAssertEqual(comp.count, Int((0.680 * 44_100).rounded()))
        XCTAssertEqual(comp.first, 0)
        XCTAssertEqual(comp.last, 0)
        let peak = comp.map { abs($0) }.max() ?? 0
        XCTAssertGreaterThan(peak, 0.35)
        XCTAssertLessThanOrEqual(peak, 0.45)
    }

    func testBudgetPlanDuplicateDetectionKeywordMergeAndIconCatalog() {
        let plans = BudgetPlan.presets
        XCTAssertEqual(BudgetPlanMatcher.normalizeName("  AI   工具 "), "ai 工具")
        let dup = BudgetPlanMatcher.findDuplicateByName(in: plans, candidate: " ai  工具 ")
        XCTAssertEqual(dup?.id, "preset_ai")
        XCTAssertNil(BudgetPlanMatcher.findDuplicateByName(in: plans, candidate: "AI 工具", excludingId: "preset_ai"))
        XCTAssertNil(BudgetPlanMatcher.findDuplicateByName(in: plans, candidate: "AI-工作"))

        let merged = BudgetPlanMatcher.mergeKeywords("书,当当,Kindle", "kindle，多抓鱼, 微信读书 ,当当")
        XCTAssertEqual(merged, "书,当当,Kindle,多抓鱼,微信读书")

        let overlaps = BudgetPlanMatcher.findOverlappingKeywords(in: plans, candidateKeywords: "当当,未占用词,openai")
        XCTAssertEqual(overlaps.count, 2)
        XCTAssertTrue(overlaps[0].contains("买书"))
        XCTAssertTrue(overlaps[1].contains("AI 工具"))
        XCTAssertTrue(BudgetPlanMatcher.findOverlappingKeywords(in: plans, candidateKeywords: "当当,未占用词", excludingId: "preset_books").isEmpty)
        XCTAssertGreaterThanOrEqual(IconCatalog.groups.count, 15)
    }
}
