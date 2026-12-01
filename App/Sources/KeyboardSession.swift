#if os(iOS)
import SwiftUI
import DictationCore

/// 0.4: the page the keyboard opens (`amsdictation://keyboard?style=…`). It listens at once; Done makes the text and
/// leaves it for the keyboard, which puts it in when the owner goes back (tap ◀ at the top left).
struct KeyboardSessionView: View {
    let style: Style
    let close: () -> Void
    @EnvironmentObject private var dictation: Dictation
    @State private var ready: String?
    @State private var started = false

    private let colour = Part.dictate.colour

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Button { dictation.cancel(); close() } label: { Label("Cancel", systemImage: "xmark") }
                    .accessibilityIdentifier("keyboardSession.cancel")
                Spacer()
                Label(style.name, systemImage: style.symbol).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if let ready {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(.green)
                Text("Ready — go back").font(.title2.weight(.semibold))
                Text(ready).font(.body).multilineTextAlignment(.center).lineLimit(6)
                    .padding(10).frame(maxWidth: .infinity)
                    .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                Label("Tap ◀ at the top left to go back. The keyboard puts the text in.", systemImage: "arrow.uturn.backward")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("Done") { close() }.buttonStyle(MainButtonStyle(colour: colour))
                    .accessibilityIdentifier("keyboardSession.close")
            } else {
                switch dictation.phase {
                case .working:
                    ProgressView().controlSize(.large)
                    Text("Writing…").font(.title2.weight(.semibold))
                case .failed(let why):
                    Image(systemName: "exclamationmark.circle").font(.system(size: 48)).foregroundStyle(.orange)
                    Text(why).multilineTextAlignment(.center)
                    Button("Try again") { Task { await begin() } }.buttonStyle(MainButtonStyle(colour: colour))
                default:
                    Text(dictation.phase == .listening ? "Listening…" : "Starting…").font(.title2.weight(.semibold))
                    Button {
                        Task {
                            if let entry = await dictation.finish() {
                                HandoffBox.put(KeyboardHandoff(text: entry.text))
                                ready = entry.text
                            }
                        }
                    } label: {
                        Image(systemName: "stop.fill").font(.system(size: 40)).foregroundStyle(.white)
                            .frame(width: 120, height: 120).background(.red, in: Circle())
                    }
                    .accessibilityLabel("Done")
                    .accessibilityIdentifier("keyboardSession.done")
                    Text("Speak, then tap to finish.").foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("keyboardSession")
        .task {
            guard !started else { return }
            started = true
            await begin()
        }
    }

    private func begin() async {
        dictation.clearFailure()
        await dictation.start(style: style, app: "Keyboard")
    }
}
#endif
