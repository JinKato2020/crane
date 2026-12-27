import SwiftUI
import UIKit

struct CraneAtlasView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: ExamStore
    @State private var catalog: CraneAtlasCatalog?
    @State private var showTypes = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            let types = catalog?.referenceEntries ?? []
            let showingTypes = showTypes && !types.isEmpty
            VStack(spacing: 0) {
                if !types.isEmpty {
                    Picker("図鑑の表示", selection: $showTypes) {
                        Text("世界のクレーン").tag(false)
                        Text("クレーンの種類（CG）").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if let catalog {
                            let entries = showingTypes ? types : catalog.entries
                            Text(showingTypes ? "種類と構造　全\(entries.count)件" : "実在のクレーン　全\(entries.count)件")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .accessibilityAddTraits(.isHeader)
                            if showingTypes {
                                Text("機体の仕組みを示すイメージCGです。仕様欄では実在する機種や港の例を紹介します。")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            entryLinks(entries)
                        } else {
                            Text("図鑑のデータを読み込めませんでした。")
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
                .id(showingTypes)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("クレーン図鑑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
            }
        }
        .id(store.contentRevision)
        .task(id: store.contentRevision) { catalog = CraneAtlasCatalog.load() }
    }

    private func entryLinks(_ entries: [CraneAtlasEntry]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 288), spacing: 12)], spacing: 10) {
            ForEach(entries) { entry in
                NavigationLink {
                    CraneAtlasEntryView(entry: entry)
                } label: {
                    cover(entry)
                }
                .buttonStyle(StudyListPressStyle())
            }
        }
    }

    private func cover(_ entry: CraneAtlasEntry) -> some View {
        let stacked = typeSize >= .xxLarge
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return Card(padding: 10) {
            layout {
                CraneAtlasThumbnail(asset: entry.exterior.asset)
                    .frame(width: stacked ? 216 : 120)
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(entry.title)
                            .font(.subheadline.bold())
                            .foregroundStyle(Theme.fg)
                        if let specifications = entry.specifications {
                            Text(entry.exterior.credit == nil ? "CG · \(specifications.type)" : specifications.type)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.studyKey)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct CraneAtlasThumbnail: View {
    let asset: String

    // Anchor the crop to the cranes at the top of the tower and the roof of the gate.
    // This fraction applies only to the height that overflows the landscape frame.
    private var verticalAnchor: CGFloat {
        switch asset {
        case "atlas_skytree_cranes_20101103": return 0.18
        case "atlas_gdansk_front": return 0.04
        default: return 0.5
        }
    }

    var body: some View {
        Theme.card2
            .aspectRatio(3.0 / 2.0, contentMode: .fit)
            .overlay {
                GeometryReader { frame in
                    CraneAtlasPhoto(asset: asset) { photo in
                        let size = frame.size
                        let overflow = max(0, size.width * photo.size.height / photo.size.width - size.height)
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size.width, height: size.height, alignment: .top)
                            .offset(y: -overflow * verticalAnchor)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct CraneAtlasEntryView: View {
    let entry: CraneAtlasEntry
    @State private var zoom: ZoomItem?

    private struct ZoomItem: Identifiable {
        let figure: CraneAtlasFigure
        let image: UIImage
        var id: String { figure.id }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(entry.subtitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    figureSection(entry.exterior)
                }
                if let specifications = entry.specifications {
                    specificationsSection(specifications)
                }
                if let fieldCase = entry.fieldCase {
                    fieldCaseSection(fieldCase)
                }
                if let trivia = entry.trivia, !trivia.isEmpty {
                    triviaSection(trivia)
                }
                ForEach(entry.details) { figure in
                    figureSection(figure)
                }
            }
            .padding(16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(entry.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $zoom) { item in
            ZoomableFigureView(image: item.image, caption: item.figure.title) { zoom = nil }
        }
    }

    private func specificationsSection(_ specifications: CraneAtlasSpecifications) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("機体情報とスペック")
                .font(.title3.bold())
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            Text(specifications.scope)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 10) {
                specificationRow("種類", specifications.type)
                ForEach(specifications.items) { item in
                    Divider()
                    specificationRow(item.label, item.value)
                }
            }
            if let note = specifications.note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Link(destination: specifications.sourceURL) {
                Label(specifications.sourceName, systemImage: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 44)
            }
            ForEach(specifications.additionalSources ?? []) { source in
                Link(destination: source.url) {
                    Label(source.title, systemImage: "arrow.up.right")
                        .font(.footnote.weight(.semibold))
                        .frame(minHeight: 44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.fg.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func specificationRow(_ label: String, _ value: String) -> some View {
        let labelText = Text(label).font(.subheadline).foregroundStyle(Theme.muted)
        let valueText = Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.fg)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                labelText.fixedSize()
                Spacer(minLength: 0)
                valueText.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                labelText
                valueText.fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
    }

    private func fieldCaseSection(_ fieldCase: CraneAtlasFieldCase) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("この現場での使われ方")
                .font(.headline)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            Text(fieldCase.location)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.fg)
            Text(fieldCase.story)
                .font(.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            Link(destination: fieldCase.sourceURL) {
                Label("出典・関連資料", systemImage: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func triviaSection(_ trivia: [CraneAtlasTrivia]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("なるほど！")
                .font(.title3.bold())
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            ForEach(trivia) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(Theme.fg)
                        .accessibilityAddTraits(.isHeader)
                    Text(item.story)
                        .font(.body)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                    Link(destination: item.sourceURL) {
                        Label(item.sourceName, systemImage: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 4)
                .background(Theme.fg.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func figureSection(_ figure: CraneAtlasFigure) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(figure.title)
                .font(.headline)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)

            CraneAtlasPhoto(asset: figure.asset) { photo in
                Button { zoom = ZoomItem(figure: figure, image: photo) } label: {
                    CraneAtlasFittedImage(photo: photo)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(.black.opacity(0.65), in: Circle())
                                .padding(10)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(figure.title)を拡大")
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(figure.descriptionText)
                .font(.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            if let credit = figure.credit {
                Text(credit)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) { creditLinks(figure) }.fixedSize()
                    VStack(alignment: .leading, spacing: 0) { creditLinks(figure) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func creditLinks(_ figure: CraneAtlasFigure) -> some View {
        ForEach(figure.creditLinks, id: \.self) { url in
            let license = url.host == "creativecommons.org" || url.path.hasSuffix("copyright.html")
            Link(destination: url) {
                Label(license ? "利用条件" : "写真の出典", systemImage: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
    }
}

private struct CraneAtlasFittedImage: View {
    let photo: UIImage

    var body: some View {
        // Use the delivered photograph's displayed dimensions, including its orientation.
        Image(uiImage: photo)
            .resizable()
            .aspectRatio(photo.size, contentMode: .fit)
            .frame(maxWidth: .infinity)
    }
}

private struct CraneAtlasPhoto<Content: View>: View {
    let asset: String
    @ViewBuilder let content: (UIImage) -> Content
    @State private var photo: UIImage?

    var body: some View {
        Group {
            if let photo {
                content(photo)
            } else {
                Color(hex: 0x18202B)
                    .aspectRatio(1.65, contentMode: .fit)
                    .accessibilityLabel("画像を読み込めませんでした")
            }
        }
        .task(id: asset) {
            guard let path = ContentOTA.imagePath(name: asset), let image = UIImage(contentsOfFile: path) else {
                photo = nil
                return
            }
            // The original Sky Tree JPEGs have upright pixels but a stale 90° EXIF
            // thumbnail. Ignore that rotation only for these two legacy cached photos.
            if (asset == "atlas_skytree_cranes_20101103" || asset == "atlas_skytree_site_20101103"),
               let pixels = image.cgImage, pixels.height > pixels.width, image.imageOrientation != .up {
                photo = UIImage(cgImage: pixels, scale: image.scale, orientation: .up)
            } else {
                photo = image
            }
        }
    }
}
