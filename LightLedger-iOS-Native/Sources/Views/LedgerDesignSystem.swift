import SwiftUI
import UIKit

/// 1:1 SwiftUI Design System mirroring Android LedgerVisuals.java & SuccessCompletionView.java.
enum LedgerTheme {
    static let pageTop = Color(red: 232/255, green: 242/255, blue: 237/255)
    static let pageMid = Color(red: 244/255, green: 248/255, blue: 246/255)
    static let pageBottom = Color(red: 242/255, green: 246/255, blue: 244/255)
    static let surfaceSubtle = Color(red: 246/255, green: 250/255, blue: 248/255)
    static let surfaceOrb = Color(red: 235/255, green: 243/255, blue: 239/255)
    static let ink = Color(red: 19/255, green: 27/255, blue: 23/255)
    static let muted = Color(red: 102/255, green: 115/255, blue: 108/255)
    static let subtle = Color(red: 148/255, green: 160/255, blue: 154/255)
    static let line = Color(red: 19/255, green: 44/255, blue: 34/255).opacity(0.095)
    static let green = Color(red: 25/255, green: 135/255, blue: 84/255)
    static let greenBright = Color(red: 45/255, green: 182/255, blue: 118/255)
    static let greenSoft = Color(red: 224/255, green: 246/255, blue: 234/255)
    static let mintOnDark = Color(red: 122/255, green: 235/255, blue: 178/255)
    static let coral = Color(red: 212/255, green: 88/255, blue: 76/255)
    static let overRed = Color(red: 217/255, green: 56/255, blue: 46/255)
    static let overOnDark = Color(red: 255/255, green: 118/255, blue: 108/255)
    static let overSoft = Color(red: 254/255, green: 234/255, blue: 232/255)
    static let amber = Color(red: 214/255, green: 140/255, blue: 40/255)
    static let planBlue = Color(red: 66/255, green: 108/255, blue: 224/255)
    static let planBlueSoft = Color(red: 236/255, green: 241/255, blue: 254/255)
    static let heroForestTop = Color(red: 14/255, green: 31/255, blue: 25/255)
    static let heroForestMid = Color(red: 23/255, green: 52/255, blue: 42/255)
    static let heroForestBottom = Color(red: 15/255, green: 36/255, blue: 28/255)
    static let obsidianTop = Color(red: 20/255, green: 21/255, blue: 24/255)
    static let obsidianMid = Color(red: 8/255, green: 9/255, blue: 11/255)
    static let obsidianBottom = Color(red: 3/255, green: 3/255, blue: 4/255)

    static let categoryAccents: [Color] = [
        Color(red: 217/255, green: 122/255, blue: 42/255),
        Color(red: 214/255, green: 88/255, blue: 122/255),
        Color(red: 42/255, green: 134/255, blue: 196/255),
        Color(red: 124/255, green: 94/255, blue: 214/255),
        Color(red: 28/255, green: 148/255, blue: 94/255),
        Color(red: 214/255, green: 92/255, blue: 82/255),
        Color(red: 74/255, green: 108/255, blue: 240/255),
        Color(red: 24/255, green: 154/255, blue: 168/255)
    ]

    static let categoryPastels: [Color] = [
        Color(red: 254/255, green: 243/255, blue: 232/255),
        Color(red: 253/255, green: 239/255, blue: 244/255),
        Color(red: 235/255, green: 245/255, blue: 253/255),
        Color(red: 243/255, green: 239/255, blue: 253/255),
        Color(red: 232/255, green: 247/255, blue: 239/255),
        Color(red: 253/255, green: 239/255, blue: 238/255),
        Color(red: 237/255, green: 241/255, blue: 254/255),
        Color(red: 232/255, green: 247/255, blue: 248/255)
    ]

    static let planAccents: [Color] = [
        Color(red: 66/255, green: 108/255, blue: 224/255),
        Color(red: 124/255, green: 94/255, blue: 214/255),
        Color(red: 24/255, green: 154/255, blue: 168/255),
        Color(red: 217/255, green: 122/255, blue: 42/255),
        Color(red: 214/255, green: 88/255, blue: 122/255),
        Color(red: 28/255, green: 148/255, blue: 94/255)
    ]

    static func categoryPaletteIndex(name: String, icon: String, income: Bool) -> Int {
        if income { return 4 }
        let key = "\(name) \(icon)"
        if key.contains("餐") || key.contains("食") || key.contains("咖啡") || key.contains("☕") || key.contains("🍜") { return 0 }
        if key.contains("购") || key.contains("商") || key.contains("🛍") || key.contains("🛒") { return 1 }
        if key.contains("交") || key.contains("车") || key.contains("🚕") || key.contains("🚇") { return 2 }
        if key.contains("娱") || key.contains("影") || key.contains("游") || key.contains("🎬") { return 3 }
        if key.contains("居") || key.contains("房") || key.contains("🏠") { return 4 }
        if key.contains("医") || key.contains("药") || key.contains("💊") { return 5 }
        if key.contains("学") || key.contains("书") || key.contains("📚") { return 6 }
        if key.contains("其") || key.contains("礼") || key.contains("红") || key.contains("✨") { return 7 }
        return abs(key.hashValue) % categoryAccents.count
    }

    static func categoryAccent(_ cat: LedgerCategory?) -> Color {
        categoryAccents[categoryPaletteIndex(name: cat?.name ?? "", icon: cat?.icon ?? "", income: cat?.entryType == .income)]
    }

    static func categoryPastel(_ cat: LedgerCategory?) -> Color {
        categoryPastels[categoryPaletteIndex(name: cat?.name ?? "", icon: cat?.icon ?? "", income: cat?.entryType == .income)]
    }

    static func planAccent(_ index: Int) -> Color {
        planAccents[abs(index) % planAccents.count]
    }

    static func quickNotes(for categoryName: String, income: Bool) -> [String] {
        if income {
            if categoryName.contains("工资") { return ["月薪", "绩效奖金", "年终奖", "补贴"] }
            if categoryName.contains("红包") { return ["家人红包", "朋友红包", "节日红包", "群红包"] }
            if categoryName.contains("退款") { return ["商品退款", "外卖退款", "差价退回"] }
            return ["转账收款", "报销入账", "兼职收入", "理财收益"]
        }
        if categoryName.contains("餐") { return ["早餐", "午餐", "晚餐", "咖啡奶茶", "外卖", "聚餐"] }
        if categoryName.contains("购") { return ["日用品", "超市", "网购", "服饰", "数码"] }
        if categoryName.contains("交") { return ["地铁", "打车", "公交", "加油", "停车费"] }
        if categoryName.contains("娱") { return ["电影", "朋友聚会", "游戏", "运动健身"] }
        if categoryName.contains("居") { return ["房租", "水电燃气", "话费宽带", "物业费"] }
        if categoryName.contains("医") { return ["买药", "挂号诊疗", "体检"] }
        if categoryName.contains("学") { return ["买书", "课程学习", "软件会员", "文具"] }
        return ["日常开销", "人情礼金", "快递寄件", "会员续费"]
    }

    static func compactYuan(_ v: Double) -> String {
        if abs(v - v.rounded()) < 0.005 { return String(format: "%.0f", v) }
        return String(format: "%.2f", v)
    }

    static func compactCell(_ v: Double) -> String {
        if v >= 10_000 { return String(format: "%.1fw", v / 10_000) }
        if v >= 1_000 { return String(format: "%.0f", v) }
        if abs(v - v.rounded()) < 0.005 { return String(format: "%.0f", v) }
        return String(format: "%.1f", v)
    }
}

/// Atmospheric botanical-pearl backdrop matching Android AtmosphericCanvasDrawable.
struct AtmosphericCanvasBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [LedgerTheme.pageTop, LedgerTheme.pageMid, LedgerTheme.pageBottom],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color(red: 168/255, green: 232/255, blue: 200/255).opacity(0.32), .clear],
                center: UnitPoint(x: 0.90, y: 0.06),
                startRadius: 10, endRadius: 340
            )
            RadialGradient(
                colors: [Color.white.opacity(0.38), .clear],
                center: UnitPoint(x: 0.08, y: 0.48),
                startRadius: 10, endRadius: 300
            )
        }
        .ignoresSafeArea()
    }
}

/// Apple Finance typographic hierarchy (refined ¥ prefix + crisp integer + subtle .00 cents).
struct StyledMoneyText: View {
    let amount: Double
    var prefix: String = ""
    var fontSize: CGFloat = 35
    var color: Color = .white
    var prefixScale: CGFloat = 0.60
    var decimalScale: CGFloat = 0.68

    var body: some View {
        let formatted = String(format: "%.2f", abs(amount))
        let parts = formatted.split(separator: ".")
        let intPart = String(parts.first ?? "0")
        let decPart = parts.count > 1 ? ".\(parts[1])" : ".00"
        HStack(alignment: .firstTextBaseline, spacing: 0.5) {
            Text("\(prefix)¥")
                .font(.system(size: fontSize * prefixScale, weight: .medium, design: .rounded))
                .foregroundStyle(color.opacity(0.72))
            Text(intPart)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(decPart)
                .font(.system(size: fontSize * decimalScale, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color.opacity(0.72))
        }
    }
}

/// Pure-Black Smoked Obsidian Liquid Glass card (Home Hero & Stats Analytics Hero).
struct ObsidianGlassCard<Content: View>: View {
    var radius: CGFloat = 28
    var padding: EdgeInsets = EdgeInsets(top: 18, leading: 20, bottom: 16, trailing: 20)
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                ZStack {
                    LinearGradient(
                        colors: [LedgerTheme.obsidianTop, LedgerTheme.obsidianMid, LedgerTheme.obsidianBottom],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [Color.white.opacity(0.10), .clear],
                        center: UnitPoint(x: 0.86, y: 0.10), startRadius: 4, endRadius: 240
                    )
                    VStack {
                        LinearGradient(colors: [Color.white.opacity(0.085), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 54)
                        Spacer()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.42), .gray.opacity(0.18), .white.opacity(0.28)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.95
                    )
            )
            .shadow(color: Color.black.opacity(0.24), radius: 18, y: 10)
    }
}

/// Deep Forest-Obsidian Hero Card (Calendar Month Hero).
struct ForestObsidianHeroCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 13, trailing: 16))
            .background(
                ZStack {
                    LinearGradient(
                        colors: [LedgerTheme.heroForestTop, LedgerTheme.heroForestMid, LedgerTheme.heroForestBottom],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [Color(red: 52/255, green: 214/255, blue: 146/255).opacity(0.29), .clear],
                        center: UnitPoint(x: 0.86, y: 0.12), startRadius: 4, endRadius: 240
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color(red: 218/255, green: 255/255, blue: 238/255).opacity(0.35), lineWidth: 0.9)
            )
            .shadow(color: Color(red: 14/255, green: 42/255, blue: 30/255).opacity(0.22), radius: 16, y: 8)
    }
}

/// Luminous Frosted White (or Over-Limit Rose) Apple Liquid Glass Card.
struct FrostedGlassCard<Content: View>: View {
    var radius: CGFloat = 24
    var isOverLimit: Bool = false
    var padding: EdgeInsets = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(
                LinearGradient(
                    colors: isOverLimit
                        ? [Color(red: 1, green: 0.97, blue: 0.968), Color(red: 0.996, green: 0.933, blue: 0.925)]
                        : [Color.white.opacity(0.94), Color(red: 251/255, green: 254/255, blue: 252/255).opacity(0.88)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        isOverLimit ? LedgerTheme.overRed.opacity(0.34) : Color.white.opacity(0.95),
                        lineWidth: 0.95
                    )
            )
            .shadow(color: (isOverLimit ? LedgerTheme.overRed : Color(red: 14/255, green: 42/255, blue: 30/255)).opacity(0.06), radius: 12, y: 5)
    }
}

/// 1:1 Android 2 + 1 + 2 Flush Frosted Bottom Dock + Precision-Milled Smoked Obsidian '+' Orb.
struct BottomGlassDock: View {
    @Binding var selectedTab: Int
    let onTapAdd: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    dockTab(index: 0, title: "明细", symbol: "doc.text")
                    dockTab(index: 1, title: "统计", symbol: "chart.bar.fill")
                    Spacer().frame(width: 70)
                    dockTab(index: 2, title: "日历", symbol: "calendar")
                    dockTab(index: 3, title: "设置", symbol: "gearshape")
                }
                .padding(.horizontal, 6)
                .padding(.top, 6)
                .padding(.bottom, 6)
            }
            .background(
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color.white.opacity(0.76))
                    .overlay(alignment: .top) {
                        Rectangle().fill(LedgerTheme.line).frame(height: 0.8)
                    }
                    .ignoresSafeArea(edges: .bottom)
            )
            .padding(.top, 11)

            // Precision-milled smoked obsidian Liquid Glass '+' orb rising cleanly above the dock
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onTapAdd()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.96))
                        .frame(width: 60, height: 60)
                        .shadow(color: Color.black.opacity(0.24), radius: 12, y: 6)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 34/255, green: 36/255, blue: 41/255), Color(red: 12/255, green: 13/255, blue: 16/255), Color(red: 2/255, green: 2/255, blue: 3/255)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 55, height: 55)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(colors: [.white.opacity(0.84), .gray.opacity(0.32), .white.opacity(0.62)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    lineWidth: 1.1
                                )
                        )
                        .overlay(alignment: .top) {
                            Ellipse()
                                .fill(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom))
                                .frame(width: 38, height: 22)
                                .offset(y: 2)
                        }
                    Image(systemName: "plus")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.45), radius: 4)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("记账")
        }
    }

    private func dockTab(index: Int, title: String, symbol: String) -> some View {
        let active = selectedTab == index
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            selectedTab = index
        } label: {
            VStack(spacing: 2.5) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? LedgerTheme.green : LedgerTheme.muted)
                    .frame(height: 22)
                Text(title)
                    .font(.system(size: 10.5, weight: active ? .bold : .medium))
                    .foregroundStyle(active ? LedgerTheme.green : LedgerTheme.muted)
                Capsule()
                    .fill(LedgerTheme.green)
                    .frame(width: 12, height: 2.2)
                    .opacity(active ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Interactive Apple-Stocks monotone cubic spline curve matching Android SpendingCurveView.
struct SpendingCurveCanvasView: View {
    let values: [Double]
    let labels: [String]
    let fullLabels: [String]
    let defaultHighlight: Int
    let income: Bool
    @State private var selectedIndex: Int?

    private var activeIndex: Int? {
        let maxVal = values.max() ?? 0
        guard maxVal > 0.004 else { return nil }
        if let s = selectedIndex, values.indices.contains(s) { return s }
        if values.indices.contains(defaultHighlight), values[defaultHighlight] > 0.004 { return defaultHighlight }
        return values.enumerated().max(by: { $0.element < $1.element })?.offset
    }

    var body: some View {
        GeometryReader { geo in
            let w = max(120, geo.size.width)
            let h = max(100, geo.size.height)
            let padL: CGFloat = 12
            let padR: CGFloat = 12
            let topPad: CGFloat = 26
            let bottomY = h - 19
            let plotH = max(12, bottomY - topPad)
            let plotW = max(12, w - padL - padR)
            let n = values.count
            let maxVal = values.max() ?? 0
            let hasData = maxVal > 0.004 && n >= 2
            let lineColor = income ? Color(red: 108/255, green: 242/255, blue: 174/255) : Color(red: 112/255, green: 238/255, blue: 176/255)

            Canvas { ctx, _ in
                // Horizontal hairlines
                for y in [topPad, topPad + plotH * 0.5, bottomY] {
                    var p = Path()
                    p.move(to: CGPoint(x: padL, y: y))
                    p.addLine(to: CGPoint(x: w - padR, y: y))
                    ctx.stroke(p, with: .color(.white.opacity(0.095)), lineWidth: 0.75)
                }

                guard n >= 2 else { return }
                let xs = (0..<n).map { padL + plotW * CGFloat($0) / CGFloat(n - 1) }
                let ys = (0..<n).map { bottomY - (hasData ? CGFloat(values[$0] / maxVal) * plotH : 0) }

                if hasData {
                    var slopes = [CGFloat](repeating: 0, count: n - 1)
                    var tangents = [CGFloat](repeating: 0, count: n)
                    for i in 0..<(n - 1) {
                        slopes[i] = (ys[i + 1] - ys[i]) / max(0.001, xs[i + 1] - xs[i])
                    }
                    tangents[0] = slopes[0]
                    tangents[n - 1] = slopes[n - 2]
                    for i in 1..<(n - 1) {
                        tangents[i] = slopes[i - 1] * slopes[i] <= 0 ? 0 : 0.5 * (slopes[i - 1] + slopes[i])
                    }
                    for i in 0..<(n - 1) {
                        if abs(slopes[i]) < 1e-5 {
                            tangents[i] = 0; tangents[i + 1] = 0
                        } else {
                            let a = tangents[i] / slopes[i]
                            let b = tangents[i + 1] / slopes[i]
                            let mag = hypot(a, b)
                            if mag > 3 {
                                let s = 3 / mag
                                tangents[i] = s * a * slopes[i]
                                tangents[i + 1] = s * b * slopes[i]
                            }
                        }
                    }

                    var curve = Path()
                    curve.move(to: CGPoint(x: xs[0], y: ys[0]))
                    for i in 0..<(n - 1) {
                        let dx = (xs[i + 1] - xs[i]) / 3
                        let c1y = min(bottomY, max(topPad, ys[i] + tangents[i] * dx))
                        let c2y = min(bottomY, max(topPad, ys[i + 1] - tangents[i + 1] * dx))
                        curve.addCurve(
                            to: CGPoint(x: xs[i + 1], y: ys[i + 1]),
                            control1: CGPoint(x: xs[i] + dx, y: c1y),
                            control2: CGPoint(x: xs[i + 1] - dx, y: c2y)
                        )
                    }

                    var area = curve
                    area.addLine(to: CGPoint(x: xs[n - 1], y: bottomY))
                    area.addLine(to: CGPoint(x: xs[0], y: bottomY))
                    area.closeSubpath()
                    ctx.fill(area, with: .linearGradient(
                        Gradient(colors: [Color(red: 86/255, green: 238/255, blue: 162/255).opacity(0.32), .clear]),
                        startPoint: CGPoint(x: 0, y: topPad), endPoint: CGPoint(x: 0, y: bottomY)
                    ))
                    ctx.stroke(curve, with: .color(lineColor.opacity(0.24)), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                    ctx.stroke(curve, with: .color(lineColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                    if let si = activeIndex, si < n {
                        let sx = xs[si], sy = ys[si]
                        var guide = Path()
                        guide.move(to: CGPoint(x: sx, y: sy + 5))
                        guide.addLine(to: CGPoint(x: sx, y: bottomY))
                        ctx.stroke(guide, with: .color(lineColor.opacity(0.35)), lineWidth: 1)

                        ctx.fill(Path(ellipseIn: CGRect(x: sx - 8, y: sy - 8, width: 16, height: 16)), with: .color(lineColor.opacity(0.26)))
                        ctx.fill(Path(ellipseIn: CGRect(x: sx - 4, y: sy - 4, width: 8, height: 8)), with: .color(lineColor))
                        ctx.fill(Path(ellipseIn: CGRect(x: sx - 1.7, y: sy - 1.7, width: 3.4, height: 3.4)), with: .color(.white))

                        let dayTag = fullLabels.indices.contains(si) ? fullLabels[si] : ""
                        let tip = dayTag.isEmpty ? "¥\(LedgerTheme.compactYuan(values[si]))" : "\(dayTag) · ¥\(LedgerTheme.compactYuan(values[si]))"
                        let resolved = ctx.resolve(Text(tip).font(.system(size: 10.5, weight: .semibold)).foregroundColor(.white))
                        let textSz = resolved.measure(in: CGSize(width: w, height: 22))
                        let pillW = textSz.width + 14
                        let pillH: CGFloat = 19
                        let px = min(w - padR - pillW * 0.5, max(padL + pillW * 0.5, sx))
                        let py = max(1, min(topPad - pillH - 4, sy - pillH - 10))
                        let rect = CGRect(x: px - pillW * 0.5, y: py, width: pillW, height: pillH)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: pillH * 0.5), with: .color(Color(red: 22/255, green: 24/255, blue: 28/255).opacity(0.92)))
                        ctx.stroke(Path(roundedRect: rect, cornerRadius: pillH * 0.5), with: .color(.white.opacity(0.42)), lineWidth: 0.8)
                        ctx.draw(resolved, at: CGPoint(x: px, y: py + pillH * 0.5))
                    }
                } else {
                    let msg = ctx.resolve(Text("记账后将自动绘制消费趋势曲线").font(.system(size: 11)).foregroundColor(.white.opacity(0.5)))
                    ctx.draw(msg, at: CGPoint(x: w * 0.5, y: topPad + plotH * 0.52))
                }

                for i in 0..<n {
                    guard labels.indices.contains(i), !labels[i].isEmpty else { continue }
                    let isAct = hasData && activeIndex == i
                    let lbl = ctx.resolve(Text(labels[i]).font(.system(size: 9.8, weight: .medium)).foregroundColor(isAct ? .white : .white.opacity(0.56)))
                    ctx.draw(lbl, at: CGPoint(x: xs[i], y: h - 8))
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        guard hasData else { return }
                        let rel = min(1, max(0, (val.location.x - padL) / plotW))
                        let idx = Int((rel * CGFloat(n - 1)).rounded())
                        if idx != selectedIndex {
                            selectedIndex = idx
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    }
            )
        }
    }
}

/// 8pt Apple-Storage horizontal jewel proportion strip matching Android ProportionStripView.
struct ProportionStripView: View {
    let slices: [(Double, Color)]
    let total: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let r = h * 0.5
            let full = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: r)
            ctx.fill(full, with: .color(Color(red: 18/255, green: 46/255, blue: 34/255).opacity(0.07)))
            let active = slices.filter { $0.0 > 0.001 }
            guard total > 0.001, !active.isEmpty else { return }
            let gap: CGFloat = 2.5
            let usableW = max(1, w - gap * CGFloat(active.count - 1))
            var x: CGFloat = 0
            for (idx, slice) in active.enumerated() {
                let segW = idx == active.count - 1 ? max(2, w - x) : max(4, CGFloat(slice.0 / total) * usableW)
                let seg = Path(roundedRect: CGRect(x: x, y: 0, width: min(w - x, segW), height: h), cornerRadius: r * 0.55)
                ctx.fill(seg, with: .color(slice.1))
                x += segW + gap
            }
        }
        .frame(height: 8)
    }
}

/// 1:1 1750ms Smoked Obsidian kinetic checkmark island matching Android SuccessCompletionView.java.
struct SuccessCompletionIslandView: View {
    let onFinished: () -> Void
    @State private var startDate = Date()
    @State private var soundFired = false
    @State private var finishFired = false

    private static let sparks: [(Double, Double, Double, Double)] = [
        (-152, 42, 520, 3.0), (-118, 36, 545, 2.2), (-76, 32, 515, 2.6),
        (-38, 44, 505, 3.2), (-10, 50, 530, 2.3), (22, 46, 525, 3.0),
        (58, 34, 555, 2.2), (106, 34, 540, 2.4), (142, 42, 520, 2.9), (176, 48, 535, 2.3)
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsedMs = timeline.date.timeIntervalSince(startDate) * 1000.0
            let depart = smooth(unit((elapsedMs - 1450.0) / 300.0))
            let opacity = max(0, 1.0 - depart)
            let morph = min(1.0, pow(unit(elapsedMs / 520.0), 0.48))

            Canvas { ctx, size in
                guard opacity > 0.002 else { return }
                let targetW: CGFloat = 152, targetH: CGFloat = 88
                let w = lerpCG(min(size.width - 32, 340), targetW, morph)
                let h = lerpCG(240, targetH, morph)
                let left = (size.width - w) * 0.5
                let top = lerpCG(120, 58, morph) - CGFloat(4.0 * depart)
                let rect = CGRect(x: left, y: top, width: w, height: h)
                let radius = lerpCG(28, targetH * 0.5, morph)
                let cx = rect.midX, cy = rect.midY
                let pill = Path(roundedRect: rect, cornerRadius: radius)

                ctx.opacity = opacity
                ctx.fill(pill, with: .linearGradient(
                    Gradient(colors: [Color(red: 18/255, green: 19/255, blue: 22/255), Color(red: 6/255, green: 6/255, blue: 8/255), Color(red: 2/255, green: 2/255, blue: 3/255)]),
                    startPoint: CGPoint(x: cx, y: top), endPoint: CGPoint(x: cx, y: top + h)
                ))

                ctx.drawLayer { layer in
                    layer.clip(to: pill)
                    // Triple shockwaves
                    for (delay, dur, sR, eR, opMul) in [(470.0, 560.0, 14.0, 74.0, 0.45), (580.0, 600.0, 16.0, 78.0, 0.32), (610.0, 480.0, 10.0, 76.0, 0.65)] {
                        let p = unit((elapsedMs - delay) / dur)
                        if p > 0 && p < 1 {
                            let r = lerpCG(CGFloat(sR), CGFloat(eR), 1 - (1 - p) * (1 - p))
                            let a = (1 - p) * (1 - p) * 0.65 * opMul
                            layer.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                                         with: .color(.white.opacity(a)), lineWidth: CGFloat(max(0.7, 1.8 * (1 - 0.5 * p))))
                        }
                    }

                    // Orbital platinum ring
                    let ringP = min(1.0, pow(unit((elapsedMs - 310.0) / 410.0), 0.55))
                    if ringP > 0 {
                        let ringR: CGFloat = 25.5 * CGFloat(1.0 + 0.07 * sin(.pi * unit((elapsedMs - 540.0) / 260.0)))
                        let startDeg = -115.0 + (elapsedMs - 310.0) * 0.11
                        var arc = Path()
                        arc.addArc(center: CGPoint(x: cx, y: cy), radius: ringR,
                                   startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + 360 * ringP), clockwise: false)
                        layer.stroke(arc, with: .color(.white.opacity(0.92)), style: StrokeStyle(lineWidth: 2.35, lineCap: .round))
                    }

                    // 10 diamond-silver glints
                    for (idx, s) in Self.sparks.enumerated() {
                        let p = unit((elapsedMs - s.2) / 740.0)
                        if p > 0 && p < 1 {
                            let eased = 1 - pow(1 - p, 3)
                            let rad = s.0 * .pi / 180.0
                            let dist = 21.0 + s.1 * eased
                            let sx = cx + CGFloat(cos(rad) * dist)
                            let sy = cy + CGFloat(sin(rad) * dist)
                            let a = sin(.pi * pow(p, 0.65)) * (idx % 2 == 0 ? 0.88 : 0.64)
                            let sz = CGFloat(s.3 * (1.2 - 0.6 * p))
                            layer.fill(diamondPath(x: sx, y: sy, size: sz), with: .color(.white.opacity(a)))
                        }
                    }

                    // Kinetic pure-white checkmark
                    let checkP = min(1.0, pow(unit((elapsedMs - 390.0) / 340.0), 0.52))
                    if checkP > 0 {
                        let pop = 1.0 + 0.12 * sin(.pi * unit((elapsedMs - 640.0) / 240.0))
                        let sc = CGFloat((0.90 + 0.10 * checkP) * pop)
                        let p0 = CGPoint(x: cx - 12.2 * sc, y: cy + 1.0 * sc)
                        let p1 = CGPoint(x: cx - 3.2 * sc, y: cy + 10.2 * sc)
                        let p2 = CGPoint(x: cx + 13.8 * sc, y: cy - 9.2 * sc)
                        var full = Path()
                        full.move(to: p0); full.addLine(to: p1); full.addLine(to: p2)
                        let trimmed = full.trimmedPath(from: 0, to: CGFloat(checkP))
                        layer.stroke(trimmed, with: .color(.white.opacity(0.24)), style: StrokeStyle(lineWidth: 10.0, lineCap: .round, lineJoin: .round))
                        layer.stroke(trimmed, with: .color(.white), style: StrokeStyle(lineWidth: 3.15, lineCap: .round, lineJoin: .round))
                    }
                }

                // Rotating platinum rim
                ctx.stroke(pill, with: .linearGradient(
                    Gradient(colors: [.white.opacity(0.92), .gray.opacity(0.46), .white.opacity(0.86)]),
                    startPoint: CGPoint(x: left, y: top), endPoint: CGPoint(x: left + w, y: top + h)
                ), lineWidth: 1.5)
            }
            .onChange(of: timeline.date) { _ in
                let ms = Date().timeIntervalSince(startDate) * 1000.0
                if ms >= 520 && !soundFired {
                    soundFired = true
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    LedgerEarconPlayer.shared.playCompletion()
                }
                if ms >= 1750 && !finishFired {
                    finishFired = true
                    onFinished()
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func diamondPath(x: CGFloat, y: CGFloat, size: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: x, y: y - size * 1.5))
        p.addLine(to: CGPoint(x: x + size * 0.28, y: y - size * 0.28))
        p.addLine(to: CGPoint(x: x + size * 1.5, y: y))
        p.addLine(to: CGPoint(x: x + size * 0.28, y: y + size * 0.28))
        p.addLine(to: CGPoint(x: x, y: y + size * 1.5))
        p.addLine(to: CGPoint(x: x - size * 0.28, y: y + size * 0.28))
        p.addLine(to: CGPoint(x: x - size * 1.5, y: y))
        p.addLine(to: CGPoint(x: x - size * 0.28, y: y - size * 0.28))
        p.closeSubpath()
        return p
    }

    private func unit(_ v: Double) -> Double { max(0, min(1, v)) }
    private func smooth(_ v: Double) -> Double { v * v * (3 - 2 * v) }
    private func lerpCG(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat { a + (b - a) * CGFloat(t) }
}
