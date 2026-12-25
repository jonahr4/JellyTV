import SwiftUI

/// A setting that opens a list to choose from, like the Apple TV's own Settings.
///
/// SwiftUI's picker opened an empty page here on tvOS 27, and its menu style leaves out the title.
struct ChoiceRow<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    var body: some View {
        NavigationLink {
            ChoiceList(title: title, selection: $selection, options: options)
        } label: {
            LabeledContent(title, value: options.first { $0.value == selection }?.name ?? "")
        }
        .accessibilityIdentifier("setting.\(title)")
    }
}

private struct ChoiceList<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, name: String)]
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Value?

    var body: some View {
        VStack(spacing: 24) {
            Text(title).font(.title3).bold()
            List(options, id: \.value) { option in
                Button {
                    selection = option.value
                    dismiss()
                } label: {
                    HStack {
                        Text(option.name)
                        Spacer()
                        if option.value == selection { Image(systemName: "checkmark") }
                    }
                }
                .focused($focused, equals: option.value)
                .accessibilityAddTraits(option.value == selection ? .isSelected : [])
            }
            .defaultFocus($focused, selection)
        }
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity)
        .toolbar(.hidden, for: .tabBar)
    }
}
