import SwiftUI
import UIKit

struct CraneAtlasView: View {
    @EnvironmentObject private var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    @State private var catalog: CraneAtlasCatalog?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if let catalog {
                        ForEach(catalog.entries) { entry in
                            NavigationLink {
                                CraneAtlasEntryView(entry: entry)
                            } label: {
                                Card(padding: 14) {
                                    HStack(alignment: .top, spacing: 12) {
                                        Image(systemName: "viewfinder")
                                            .foregroundStyle(Theme.studyKey)
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(entry.title).font(.headline).foregroundStyle(Theme.fg)
                                            Text(entry.subtitle).font(.subheadline).foregroundStyle(Theme.muted)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        Image(systemName: "chevron.right").font(.caption.bold())
                                            .foregroundStyle(Theme.muted).accessibilityHidden(true)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text("図鑑のデータを読み込めませんでした。")
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("クレーン図鑑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
            }
        }
        .onAppear { catalog = CraneAtlasCatalog.load(textbook: store.textbook) }
    }
}

private struct CraneAtlasEntryView: View {
    let entry: CraneAtlasEntry
    @State private var selectedPartID: String?
    @State private var reference: TextRef?
    @State private var showFullFigure = false
    @State private var figure: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(entry.subtitle).font(.subheadline).foregroundStyle(Theme.muted)
                if let figure {
                    Text("図の番号をタップして解説を読む")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                    interactiveFigure(figure)
                    Button { showFullFigure = true } label: {
                        Label("図を拡大", systemImage: "arrow.up.left.and.arrow.down.right")
                            .frame(minHeight: 44)
                    }
                    .fullScreenCover(isPresented: $showFullFigure) {
                        ZoomableFigureView(image: figure, caption: entry.title) { showFullFigure = false }
                    }
                } else {
                    Text("図を読み込めませんでした。").foregroundStyle(Theme.muted)
                }
                if let part = entry.parts.first(where: { $0.id == selectedPartID }) ?? entry.parts.first {
                    Card(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(part.title).font(.headline).foregroundStyle(Theme.fg)
                                .accessibilityAddTraits(.isHeader)
                            Text(part.description).font(.body).foregroundStyle(Theme.fg)
                                .fixedSize(horizontal: false, vertical: true)
                            Button { reference = part.reference } label: {
                                Label("教材で確認", systemImage: "book")
                                    .frame(minHeight: 44)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .contain)
                    }
                }
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $reference) { TextbookRefSheet(ref: $0, closeLabel: "図鑑に戻る") }
        .onAppear {
            figure = loadFigureUIImage(entry.asset)
                ?? Bundle.main.path(forResource: entry.asset, ofType: "png").flatMap { UIImage(contentsOfFile: $0) }
            if selectedPartID == nil { selectedPartID = entry.parts.first?.id }
        }
    }

    private func interactiveFigure(_ figure: UIImage) -> some View {
        Image(uiImage: figure).resizable().scaledToFit()
            .accessibilityHidden(true)
            .overlay {
                GeometryReader { geometry in
                    ZStack {
                        ForEach(Array(entry.parts.enumerated()), id: \.element.id) { index, part in
                            let selected = part.id == selectedPartID
                            let target = CGPoint(x: part.x * geometry.size.width, y: part.y * geometry.size.height)
                            let marker = CGPoint(x: target.x, y: target.y - 24)
                            let leader = Path { path in
                                path.move(to: marker)
                                path.addLine(to: target)
                            }
                            leader.stroke(.white, lineWidth: 4)
                                .overlay(leader.stroke(Color(hex: 0x162B47), lineWidth: 2))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            Button { selectedPartID = part.id } label: {
                                Text("\(index + 1)")
                                    .font(.subheadline.monospacedDigit().bold())
                                    .foregroundStyle(selected ? Color.black : Color.white)
                                    .frame(width: 28, height: 28)
                                    .background(selected ? Color(hex: 0xFFD263) : Color(hex: 0x162B47), in: Circle())
                                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(part.title)
                            .accessibilityHint("役割と見分け方を表示します")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .position(marker)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line).allowsHitTesting(false))
    }
}
