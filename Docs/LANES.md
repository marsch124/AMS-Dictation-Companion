# Who writes which files (while 0.1 is being built)

One folder, three writers. Touch ONLY your own files. No `git commit`, no `xcodebuild`, no simulator.

- **Main conversation:** `project.yml`, `Core/Sources/DictationCore/Model.swift`, `Rules.swift`, `Styles.swift`,
  `KeyGesture.swift`, `LanguagePick.swift` and their tests; everything in `App/Sources` except `Store.swift`.
- **Store lane:** `Core/Sources/DictationCore/Decoding.swift`, `Merge.swift`, `Sample.swift`,
  `Core/Tests/DictationCoreTests/StoreSafetyTests.swift`, `App/Sources/Store.swift`.
- **Paper lane:** `Tools/*`, `.github/workflows/*`, `README.md`, `Docs/SPEC.md`,
  `Core/Sources/DictationCore/Guide.swift`, `App/Resources/Assets.xcassets`.

## The store's promise to the screens (`App/Sources/Store.swift`)
```swift
@MainActor final class Store: ObservableObject {
    enum FileState: Equatable { case ready, looking, waiting, damaged }
    @Published private(set) var library: Library      // DictationCore.Library
    @Published private(set) var fileState: FileState
    @Published private(set) var usesICloud: Bool
    init(sample: Bool = false)                         // sample: in memory only, invented data, nothing read or written
    func save(_ word: Word)                            // add or change (stamps `changed` = now)
    func remove(_ word: Word)                          // tombstone
    func save(_ phrase: Phrase)
    func remove(_ phrase: Phrase)
    func setStyle(_ style: Style, bundleID: String, appName: String)
    func removeAppStyle(_ id: String)
    func add(_ text: TextEntry)                        // also drops texts older than Keep.days
    func remove(_ text: TextEntry)
    func removeAllTexts()
}
```

## Screens lane (second round)
Files: `App/Sources/WordsScreen.swift`, `PhrasesScreen.swift`, `TextsScreen.swift`, `StylesScreen.swift`, `GuideViews.swift`,
`UITests/*.swift`. The main conversation writes `Theme.swift` (read it first: `Part`, `MainButtonStyle`, `SideButtonStyle`,
`PartHeading`, `LanguageTag`, `macSheetSize`, `SeenApps`, `Launch`), `DictationApp.swift`, `RootView.swift`,
`DictateScreen.swift`, `SettingsScreen.swift`, the engine and the Mac files.
