import SwiftUI

/// 枠付きカード
struct Card<Content: View>: View {
    var padding: CGFloat = 15
    var radius: CGFloat = 14
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

/// 円グラフ（達成度・得点）
struct Ring: View {
    var progress: Double
    var size: CGFloat = 92
    var line: CGFloat = 9
    var label: String
    var sub: String
    var body: some View {
        ZStack {
            Circle().stroke(Theme.raise, lineWidth: line)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(label)
                    .font(.system(size: size * 0.30, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.fg)
                Text(sub)
                    .font(.system(size: max(9, size * 0.11)))
                    .foregroundColor(Theme.muted)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 分野別の横棒
struct BarRow: View {
    var name: String
    var pct: Int
    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(name).font(.subheadline).foregroundColor(Theme.fg)
                Spacer()
                Text("\(pct)%").font(.subheadline.bold().monospacedDigit()).foregroundColor(Theme.studyKey)
            }
            ProgressView(value: Double(pct), total: 100).tint(Theme.accent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(pct)％")
    }
}

/// 小さなラベル
struct Pill: View {
    var text: String
    var fg: Color
    var bg: Color
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(bg).foregroundColor(fg)
            .clipShape(Capsule())
    }
}

/// セクション見出し
struct SectionHead: View {
    var title: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(title).font(.headline).foregroundColor(Theme.fg)
            Spacer()
            if let t = trailing {
                Text(t).font(.footnote).foregroundColor(Theme.muted)
            }
        }
    }
}

struct QuestionBookmarkButton: View {
    @EnvironmentObject private var store: ExamStore
    let id: String

    var body: some View {
        let saved = store.isBookmarked(id)
        Button { store.toggleBookmark(id) } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(saved ? Theme.accent2 : Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(saved ? "ブックマーク解除" : "ブックマークに追加")
    }
}


/// 分野別の正答率を表すレーダーチャート（各分野＝1軸）。
struct RadarChart: View {
    let data: [(name: String, pct: Int)]
    var size: CGFloat = 196

    private func shortName(_ s: String) -> String {
        switch s {
        case "クレーンに関する知識": return "クレーン"
        case "原動機・電気":       return "電気"
        case "関係法令":           return "法令"
        default:                   return s
        }
    }

    // 中心・半径・各軸の点（Doubleで計算し、式を分解して型チェックを軽くする）
    private func axisPoint(cx: Double, cy: Double, radius: Double, i: Int, n: Int, frac: Double) -> CGPoint {
        let ang: Double = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(n)
        let x: Double = cx + cos(ang) * radius * frac
        let y: Double = cy + sin(ang) * radius * frac
        return CGPoint(x: x, y: y)
    }

    private func polygonPath(cx: Double, cy: Double, radius: Double, n: Int, frac: Double) -> Path {
        var p = Path()
        for i in 0..<n {
            let q = axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: frac)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }

    private func dataPath(cx: Double, cy: Double, radius: Double, n: Int) -> Path {
        var p = Path()
        for i in 0..<n {
            let frac: Double = max(0.02, Double(data[i].pct) / 100.0)
            let q = axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: frac)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }

    var body: some View {
        Canvas { ctx, sz in
            drawChart(&ctx, size: sz)
        }
        .frame(width: size, height: size)
    }

    // 描画本体は some View の型推論の外（ただのVoid関数）に出す。
    // Canvas 内の長い式を body に直書きすると型チェックが破綻する（build 2012/2013の失敗原因）。
    private func drawChart(_ ctx: inout GraphicsContext, size sz: CGSize) {
            let n = max(3, data.count)
            let cx = Double(sz.width) / 2
            let cy = Double(sz.height) / 2
            let radius = Double(min(sz.width, sz.height)) / 2 - 50
            let center = CGPoint(x: cx, y: cy)
            // Theme.gold は LinearGradient なので Canvas の .color() には渡せない。
            // Canvas 内ではブランドゴールドの単色を使う。
            let gold = Color(hex: 0xF6A425)

            // 目盛りの多角形（25/50/75/100%）
            for k in 1...4 {
                let frac = Double(k) / 4.0
                let ring = polygonPath(cx: cx, cy: cy, radius: radius, n: n, frac: frac)
                let op: Double = (k == 4) ? 0.8 : 0.33
                let lw: Double = (k == 4) ? 1.2 : 0.7
                ctx.stroke(ring, with: .color(Theme.line.opacity(op)), lineWidth: lw)
            }
            // 各軸（スポーク）
            for i in 0..<n {
                var p = Path()
                p.move(to: center)
                p.addLine(to: axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: 1.0))
                ctx.stroke(p, with: .color(Theme.line.opacity(0.45)), lineWidth: 0.7)
            }
            // データ多角形
            let dp = dataPath(cx: cx, cy: cy, radius: radius, n: n)
            ctx.fill(dp, with: .color(gold.opacity(0.30)))
            ctx.stroke(dp, with: .color(gold), lineWidth: 2)
            // 頂点
            for i in 0..<n {
                let frac: Double = max(0.02, Double(data[i].pct) / 100.0)
                let q = axisPoint(cx: cx, cy: cy, radius: radius, i: i, n: n, frac: frac)
                let dot = CGRect(x: q.x - 3, y: q.y - 3, width: 6, height: 6)
                ctx.fill(Path(ellipseIn: dot), with: .color(gold))
            }
            // ラベル（分野名＋％）
            for i in 0..<n {
                let ang: Double = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(n)
                let lx = cx + cos(ang) * (radius + 22)
                let ly = cy + sin(ang) * (radius + 16)
                let nameText = Text(shortName(data[i].name)).font(.system(size: 12.5, weight: .bold)).foregroundColor(Theme.fg)
                let pctText = Text("\(data[i].pct)%").font(.system(size: 12.5, weight: .heavy)).foregroundColor(Theme.accent2)
                ctx.draw(nameText, at: CGPoint(x: lx, y: ly - 7))
                ctx.draw(pctText, at: CGPoint(x: lx, y: ly + 8))
            }
    }
}
