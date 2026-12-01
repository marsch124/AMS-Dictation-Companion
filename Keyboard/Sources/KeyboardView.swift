#if os(iOS)
import SwiftUI
import DictationCore

final class KeyboardState: ObservableObject {
    @Published var style: Style = .tidied
    @Published var fullAccess = true
    @Published var showsGlobe = true
    @Published var note: String?
    var actions = KeyboardActions()
}

struct KeyboardActions {
    var dictate: () -> Void = {}
    var nextStyle: () -> Void = {}
    var delete: () -> Void = {}
    var space: () -> Void = {}
    var enter: () -> Void = {}
}

/// The look he picked (iPhone 4): one big microphone in the middle; style, delete, space, return and the globe around it.
struct KeyboardView: View {
    @ObservedObject var state: KeyboardState
    let globe: () -> AnyView

    private let blue = Color.blue

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: state.actions.nextStyle) {
                    Label(state.style.name, systemImage: state.style.symbol)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12).frame(height: 34)
                        .background(blue.opacity(0.15), in: Capsule())
                        .foregroundStyle(blue)
                }
                .accessibilityHint("Next style")
                .accessibilityIdentifier("keyboard.style")
                Spacer()
                if let note = state.note {
                    Text(note).font(.footnote.weight(.semibold)).foregroundStyle(.green)
                }
            }
            if state.fullAccess {
                Button(action: state.actions.dictate) {
                    VStack(spacing: 4) {
                        Image(systemName: "mic.fill").font(.system(size: 34, weight: .semibold))
                        Text("Tap to dictate").font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 112)
                    .background(blue, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .accessibilityIdentifier("keyboard.dictate")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Turn on Allow Full Access").font(.subheadline.weight(.semibold))
                    Text("Settings › General › Keyboard › Keyboards › AMS Dictation › Allow Full Access. It lets this keyboard pick up the text the app wrote. Nothing leaves your device.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                .padding(.horizontal, 10)
                .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityIdentifier("keyboard.fullAccess")
            }
            HStack(spacing: 8) {
                if state.showsGlobe { globe().frame(width: 48, height: 42) }
                key(systemImage: "space", label: "space", wide: true, action: state.actions.space)
                key(systemImage: "delete.left", label: "Delete", action: state.actions.delete)
                key(systemImage: "return", label: "Return", action: state.actions.enter)
            }
        }
        .padding(8)
    }

    private func key(systemImage: String, label: String, wide: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(maxWidth: wide ? .infinity : 56).frame(height: 42)
                .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(.primary)
        }
        .accessibilityLabel(label)
    }
}
#endif
