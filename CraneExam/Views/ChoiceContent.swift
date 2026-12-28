import SwiftUI

/// Pair each cell with its own heading when the table cannot fit across the screen.
struct ChoiceContent: View {
    let question: Question
    let index: Int
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let rows = question.choiceRows, rows.indices.contains(index),
           let headers = question.choiceHeaders, headers.count == rows[index].count {
            let stacked = typeSize > .large || headers.count > 3
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                 : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                ForEach(headers.indices, id: \.self) { column in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(headers[column]).font(.caption.bold()).foregroundColor(Theme.muted)
                        Text(rows[index][column]).font(.body).foregroundColor(Theme.fg)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            Text(question.choices[index])
                .font(.body).foregroundColor(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineSpacing(3)
        }
    }
}
