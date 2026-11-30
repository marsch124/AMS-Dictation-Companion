import Foundation

// Invented data for pictures, tests and previews. Nothing here is real: no real names, addresses or texts.

public extension Library {
    static var sample: Library {
        let now = Date().toMillisecond
        func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", n))! }
        func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600).toMillisecond }
        let words = [
            Word(id: id(1), text: "Lindqvist", heardAs: ["lind quist", "lindkvist"], changed: ago(300)),
            Word(id: id(2), text: "Kubernetes", heardAs: ["cuber netties", "cooper nettys"], changed: ago(290)),
            Word(id: id(3), text: "Norrtälje", heardAs: ["nor telje", "norr tellie"], changed: ago(280)),
            Word(id: id(4), text: "Sampletown", heardAs: ["sample town"], changed: ago(270)),
            Word(id: id(5), text: "Wiedersehen GmbH", heardAs: ["wieder sehen gmbh"], changed: ago(260)),
            Word(id: id(6), text: "Örebro", heardAs: ["ore bro", "urebro"], changed: ago(250)),
        ]
        let phrases = [
            Phrase(id: id(11), name: "my address", text: "Example Street 12, 123 45 Sampletown", changed: ago(240)),
            Phrase(id: id(12), name: "kind regards", text: "Kind regards,\nAlex Sample", changed: ago(230)),
            Phrase(id: id(13), name: "på återhörande", text: "Med vänliga hälsningar,\nAlex Sample", changed: ago(220)),
            Phrase(id: id(14), name: "meeting link", text: "https://example.com/meet/alex-sample", changed: ago(210)),
        ]
        let styles = [
            AppStyle(id: "com.tinyspeck.slackmacgap", appName: "Slack", style: .tidied, changed: ago(200)),
            AppStyle(id: "com.apple.Terminal", appName: "Terminal", style: .asSpoken, changed: ago(200)),
        ]
        func t(_ n: Int, _ hours: Double, _ lang: Language, _ style: Style, _ app: String, _ device: String, _ raw: String, _ text: String) -> TextEntry {
            TextEntry(id: id(100 + n), text: text, raw: raw, language: lang, style: style, app: app, device: device, date: ago(hours), changed: ago(hours))
        }
        let texts = [
            t(1, 1, .en, .polite, "Mail", "Mac", "hi sam um thanks for the update i will look at it tomorrow",
              "Hi Sam,\n\nThanks for the update. I will look at it tomorrow."),
            t(2, 3, .sv, .short, "Messages", "iPhone", "hej jag är på väg hem ungefär tio minuter",
              "Hej, jag är på väg hem, ungefär tio minuter."),
            t(3, 6, .de, .tidied, "Notes", "iPad", "also ich äh denke wir sollten das Treffen verschieben",
              "Ich denke, wir sollten das Treffen verschieben."),
            t(4, 20, .en, .notes, "Notes", "Mac", "shopping list milk bread two lemons coffee",
              "- Milk\n- Bread\n- Two lemons\n- Coffee"),
            t(5, 30, .sv, .polite, "Mail", "Mac", "hej lindqvist tack för mötet jag återkommer med förslag",
              "Hej Lindqvist,\n\nTack för mötet. Jag återkommer med förslag."),
            t(6, 52, .en, .asSpoken, "", "iPhone", "testing one two three this is a test",
              "testing one two three this is a test"),
            t(7, 75, .de, .short, "Messages", "iPhone", "ich bin gleich da",
              "Ich bin gleich da."),
            t(8, 100, .en, .tidied, "Chat", "iPad", "the kubernetes cluster is back up and running",
              "The Kubernetes cluster is back up and running."),
            t(9, 140, .sv, .notes, "Notes", "Mac", "att göra ringa tandläkaren boka tid i norrtälje",
              "- Ringa tandläkaren\n- Boka tid i Norrtälje"),
            t(10, 190, .de, .polite, "Mail", "Mac", "sehr geehrte damen und herren ich möchte gern einen termin vereinbaren",
              "Sehr geehrte Damen und Herren,\n\nich möchte gern einen Termin vereinbaren."),
        ]
        return Library(words: words, phrases: phrases, appStyles: styles, texts: texts)
    }
}
