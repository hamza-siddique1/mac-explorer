import SwiftUI

final class ProgressModel: ObservableObject {
    @Published var title = ""
    @Published var detail = ""
    /// nil while the amount of work is unknown.
    @Published var fraction: Double?
    @Published var cancelling = false
    var onCancel: () -> Void = {}
}

struct ProgressSheet: View {
    @ObservedObject var model: ProgressModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.title).font(.headline)
            if let fraction = model.fraction {
                ProgressView(value: fraction)
            } else {
                ProgressView().progressViewStyle(.linear)
            }
            Text(model.cancelling ? "Cancelling…" : model.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            HStack {
                Spacer()
                Button("Cancel") {
                    model.cancelling = true
                    model.onCancel()
                }
                .keyboardShortcut(.cancelAction)
                .disabled(model.cancelling)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}
