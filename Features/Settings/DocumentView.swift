import SwiftUI

/// A text file that comes with the app. Each paragraph takes focus, which is how a page of text scrolls with the remote.
struct DocumentView: View {
    let title: String
    let file: String

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                Text(title).font(.title2).bold().padding(.bottom, 16)
                ForEach(Array(Self.paragraphs(of: file).enumerated()), id: \.offset) { _, text in
                    Paragraph(text: text)
                }
            }
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        }
        .toolbar(.hidden, for: .tabBar)
    }

    static func paragraphs(of file: String) -> [String] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

private struct Paragraph: View {
    let text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        Text(text)
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(.white.opacity(isFocused ? 0.12 : 0), in: .rect(cornerRadius: 16))
            .focusable()
            .focused($isFocused)
    }
}
