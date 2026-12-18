import SwiftUI

/// A short message at the bottom of the screen, with an optional action (like a snackbar).
struct ToastMessage: Equatable, Identifiable {
    let id = UUID()
    var text: String
    var actionLabel: String?
    var duration: Duration = .seconds(4)
}

private struct ToastModifier: ViewModifier {
    @Binding var message: ToastMessage?
    var action: () -> Void
    var onDismiss: () -> Void

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                HStack(spacing: Spacing.sm) {
                    Text(message.text)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let label = message.actionLabel {
                        Button(label) {
                            self.message = nil
                            action()
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xs)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: message.id) {
                    try? await Task.sleep(for: message.duration)
                    guard !Task.isCancelled, self.message?.id == message.id else { return }
                    withAnimation { self.message = nil }
                    onDismiss()
                }
            }
        }
        .animation(.snappy, value: message)
    }
}

extension View {
    func toast(_ message: Binding<ToastMessage?>, action: @escaping () -> Void = {}, onDismiss: @escaping () -> Void = {}) -> some View {
        modifier(ToastModifier(message: message, action: action, onDismiss: onDismiss))
    }
}
