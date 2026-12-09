import Foundation
import SwiftUI
import DictationCore
#if canImport(UIKit)
import UIKit
#endif

/// Everything the app keeps, and the only thing allowed to touch disk.
/// One file in the app's iCloud folder (iPhone, iPad and Mac read the same one), merged per record before every
/// write — the pattern proven in AMS Health Mgt, in a smaller form. The rules it keeps:
///  - A file that could not be READ (not downloaded yet, locked, damaged) is never written over.
///  - This device's own full copy lives outside iCloud: read first, written at every change. What is typed while
///    iCloud is off or out of reach stays there and is merged into the shared file when iCloud is back.
///  - Entries that cannot be read are kept as they are and written back untouched.
///  - Removed records stay as empty tombstones for good; texts leave after 30 days the same way.
///  - The app's own write never wakes it up again (the file coordinator is told who is writing).
@MainActor
final class Store: ObservableObject {
    /// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
    enum FileState: Equatable {
        /// Read, or known not to exist: the app works normally.
        case ready
        /// iCloud has not said yet whether a file exists.
        case looking
        /// The file exists but cannot be read right now (not downloaded, device offline, locked).
        case waiting
        /// The file was read but is damaged. Its bytes are parked in the copies folder; a person decides.
        case damaged
    }

    @Published private(set) var library: Library
    @Published private(set) var fileState: FileState = .ready
    @Published private(set) var usesICloud: Bool
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false

    static let containerID = "iCloud.com.schabbauer.AMSDictationCompanion"
    static let fileName = "dictation.json"

    /// The library plus the entries this version cannot read (kept so they are written back as they were).
    private var file: LibraryFile { didSet { if file.library != library { library = file.library } } }
    private let isSample: Bool
    /// Where the shared file is: inside the iCloud container, or (iCloud off) a plain file on this device.
    private let dataURL: URL
    /// This device's own full copy, outside iCloud.
    private let localURL: URL
    private let copiesURL: URL
    private var watcher: FileWatcher?
    /// Made with the watcher as its presenter, so the app does not wake itself up with its own writes.
    private lazy var coordinator = NSFileCoordinator(filePresenter: watcher)
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    private var startedLooking = Date()
    private var saveWork: Task<Void, Never>?
    private var retryWork: Task<Void, Never>?

    /// "Mac", "iPhone" or "iPad" — what a text records as the device it was dictated on.
    static var deviceName: String {
        #if os(macOS)
        return "Mac"
        #else
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #endif
    }

    /// `sample: true` keeps invented data in memory only: nothing is read, nothing is written.
    init(sample: Bool = false) {
        isSample = sample
        let fm = FileManager.default
        let localDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMSDictationCompanion")
        copiesURL = localDir.appendingPathComponent("Copies")
        localURL = localDir.appendingPathComponent("dictation-local.json")
        if sample {
            file = LibraryFile(library: .sample)
            library = file.library
            usesICloud = false
            dataURL = localDir.appendingPathComponent("sample-never-written.json")
            sharedLoaded = true
            return
        }
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        let cloud = fm.url(forUbiquityContainerIdentifier: Store.containerID)
        if let cloud {
            let dir = cloud.appendingPathComponent("Documents")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            dataURL = dir.appendingPathComponent(Store.fileName)
        } else {
            // iCloud is off: the "shared" file is an ordinary file next to the local copy. It is merged into the
            // real shared file the day iCloud is back (see the offline file below).
            dataURL = localDir.appendingPathComponent(Store.fileName)
        }
        usesICloud = cloud != nil
        file = LibraryFile()
        library = file.library
        // 1. What this device itself last knew — also everything typed while iCloud was off or out of reach.
        var start = LibraryFile()
        for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where url != dataURL && fm.fileExists(atPath: url.path) {
            guard let raw = try? Data(contentsOf: url) else { continue }
            if let own = try? LibraryFile.decode(raw) { start = start.merged(with: own) } else if !raw.isEmpty { park(raw) }
        }
        file = start.pruned()
        library = file.library
        // 2. The shared file.
        watcher = FileWatcher(url: dataURL, inCloud: cloud != nil) { [weak self] in Task { @MainActor in self?.load() } }
        if cloud == nil { sharedLoaded = false }   // load() below decides: the plain file is read like the shared one
        load()
    }

    // MARK: Changes the screens make

    func save(_ word: Word) { var w = word; w.changed = .stamp; w.removed = false; change { $0.words = upsert($0.words, w) } }
    /// 0.18: one more fixed dictation for each of these words ("Fixed 12 times" on My words).
    func countFixes(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        change { lib in
            for id in ids {
                guard let i = lib.words.firstIndex(where: { $0.id == id }) else { continue }
                lib.words[i].fixed += 1   // 0.18 review: no new stamp — the merge keeps the higher count
            }
        }
    }
    func remove(_ word: Word) { var w = word; w.changed = .stamp; w.removed = true; change { $0.words = upsert($0.words, w) } }
    func save(_ phrase: Phrase) { var p = phrase; p.changed = .stamp; p.removed = false; change { $0.phrases = upsert($0.phrases, p) } }
    func remove(_ phrase: Phrase) { var p = phrase; p.changed = .stamp; p.removed = true; change { $0.phrases = upsert($0.phrases, p) } }

    /// The style chosen for one app (its bundle identifier is the record's id).
    func setStyle(_ style: Style, bundleID: String, appName: String) {
        let s = AppStyle(id: bundleID, appName: appName, style: style, changed: .stamp, removed: false)
        change { $0.appStyles = upsert($0.appStyles, s) }
    }
    func removeAppStyle(_ id: String) {
        guard var s = library.appStyles.first(where: { $0.id == id }) else { return }
        s.changed = .stamp; s.removed = true
        change { $0.appStyles = upsert($0.appStyles, s) }
    }

    /// A new text. Texts older than `Keep.days` are emptied (and kept as removed) at the same moment.
    func add(_ text: TextEntry) {
        var t = text; t.changed = .stamp; t.date = t.date.toMillisecond; t.removed = false
        change { $0.texts = upsert($0.texts, t) }
    }
    func remove(_ text: TextEntry) {
        var t = text; t.changed = .stamp; t.removed = true
        change { $0.texts = upsert($0.texts, t) }
    }
    func removeAllTexts() {
        let now = Date.stamp
        change { lib in
            for i in lib.texts.indices where !lib.texts[i].removed { lib.texts[i].removed = true; lib.texts[i].changed = now }
        }
    }

    private func upsert<T: Identifiable>(_ list: [T], _ item: T) -> [T] {
        var out = list
        if let i = out.firstIndex(where: { $0.id == item.id }) { out[i] = item } else { out.append(item) }
        return out
    }

    private func change(_ edit: (inout Library) -> Void) {
        var lib = file.library
        edit(&lib)
        file.library = lib.pruned()
        guard !isSample else { return }
        scheduleSave()
    }

    // MARK: Load

    /// What a look at the shared file can find.
    private enum Found { case read(LibraryFile), damaged(Data), unreadable, absent }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    private var sharedIsLocal: Bool {
        guard usesICloud else { return true }
        guard let v = try? dataURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    private func readShared() -> Found {
        let fm = FileManager.default
        if usesICloud { try? fm.startDownloadingUbiquitousItem(at: dataURL) }
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        if !fm.fileExists(atPath: dataURL.path) {
            // Not on this device. Does iCloud have it (an old-style stand-in file, or iCloud's own list)? Then: wait.
            return (usesICloud && (fm.fileExists(atPath: standIn.path) || watcher?.cloudHasFile == true)) ? .unreadable : .absent
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher calls load again).
        guard sharedIsLocal else { return .unreadable }
        var found = Found.unreadable
        var err: NSError?
        coordinator.coordinate(readingItemAt: dataURL, options: [.withoutChanges], error: &err) { url in
            guard let raw = try? Data(contentsOf: url) else { return }      // could not read is NOT "no file"
            if raw.isEmpty { found = .absent; return }
            if let f = try? LibraryFile.decode(raw) { found = .read(f) } else { found = .damaged(raw) }
        }
        return err == nil ? found : .unreadable
    }

    func load() {
        guard !isSample else { return }
        switch readShared() {
        case .read(let shared):
            // Merge, never a blind replace: anything this device changed that is not saved yet stays.
            let merged = file.merged(with: shared).pruned()
            if merged != file { file = merged }
            sharedLoaded = true
            fileState = .ready
            // What this device holds and the shared file lacks (made offline, or not saved yet) goes in now.
            // When nothing is missing nothing is written, so two devices never answer each other forever.
            if merged != shared || waitingToShare { scheduleSave() }
        case .damaged(let raw):
            // Never written over blind: its bytes are parked (once per content), and a person decides.
            park(raw)
            if !sharedLoaded { fileState = .damaged }
        case .unreadable:
            if !sharedLoaded { fileState = .waiting }
        case .absent:
            if sharedLoaded { break }
            if !usesICloud {
                sharedLoaded = true; fileState = .ready
                if !file.holdsNothing { scheduleSave() }
            } else if file.holdsNothing && UserDefaults.standard.bool(forKey: Store.startedWithoutWaitingKey) {
                // Asked and answered before on this device. A save still merges with the shared file if it
                // turns up later, and a file that holds nothing is never written.
                sharedLoaded = true; fileState = .ready
            } else if file.holdsNothing {
                // A device with nothing on it: "there is no file" is never decided by a timer or by iCloud's first
                // (often empty) answer. It stays "looking" until the file shows up — or the person says there is none.
                fileState = .looking
            } else if watcher?.cloudListIsKnown == true || Date().timeIntervalSince(startedLooking) > 45 {
                // This device HOLDS records and iCloud lists no file: writing cannot destroy anything.
                sharedLoaded = true; fileState = .ready
                scheduleSave()
            } else {
                fileState = .looking
            }
        }
    }

    /// The person says there is nothing from before (offered only while the state is `.looking`).
    /// A save still merges with the shared file if it turns up, and never writes a file that holds nothing.
    func startWithoutWaiting() {
        guard fileState == .looking else { return }
        // Remembered on this device, so the question is asked once, not at every start (0.1.4).
        UserDefaults.standard.set(true, forKey: Store.startedWithoutWaitingKey)
        sharedLoaded = true
        fileState = .ready
    }

    /// The person once said "Start without waiting" on this device.
    static let startedWithoutWaitingKey = "startedWithoutWaiting"

    /// The shared file is damaged and the person chose to go on with what this device holds.
    /// The damaged bytes were parked first.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        fileState = .ready
        saveNow()
    }

    /// Fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !isSample else { return }
        if usesICloud { try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL) }
        saveWork?.cancel()
        load()
        saveNow()
    }

    /// Parks bytes that could not be read, once per content (named by their size and first bytes' fingerprint).
    private func park(_ raw: Data) {
        let fingerprint = String(raw.count) + "-" + String(raw.prefix(64).reduce(UInt32(5381)) { ($0 &* 33) &+ UInt32($1) }, radix: 16)
        let url = copiesURL.appendingPathComponent("Could not be read " + fingerprint + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    // MARK: Save

    private func scheduleSave() {
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy (always), then the shared file — merged with what is there, and never over a
    /// file that exists but could not be read.
    func saveNow() {
        guard !isSample else { return }
        writeLocal()
        guard sharedLoaded else { waitingToShare = true; return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !file.holdsNothing else { return }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        guard sharedIsLocal else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
            waitingToShare = true; retrySoon(); return
        }
        var toWrite = file
        var err: NSError?
        var blocked = false, held = false, failed = false
        let fm = FileManager.default
        coordinator.coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? LibraryFile.decode(raw) {
                    // A file a newer version saved is never written by this older one.
                    guard onDisk.library.formatVersion <= Library().formatVersion else { held = true; return }
                    toWrite = onDisk.merged(with: toWrite).pruned()
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds everything
                    // from its last good read, so writing is safe.
                    park(raw)
                }
            }
            do { try toWrite.encoded().write(to: url, options: .atomic) } catch { failed = true }
        }
        if err != nil { failed = true }
        if blocked || failed { waitingToShare = true; retrySoon(); return }   // the change IS stored on this device
        if held { return }
        file = toWrite
        waitingToShare = false
        writeLocal()
        setAsideOfflineFile()
        dailySafetyCopy()
    }

    private func writeLocal() {
        guard localURL != dataURL, file.library.formatVersion <= Library().formatVersion, let bytes = try? file.encoded() else { return }
        try? bytes.write(to: localURL, options: .atomic)
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile() {
        guard usesICloud else { return }
        let offline = localURL.deletingLastPathComponent().appendingPathComponent(Store.fileName)
        guard offline != dataURL, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: copiesURL.appendingPathComponent("Saved without iCloud " + Store.stamp() + ".json"))
    }

    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
            if self?.waitingToShare == true { self?.saveNow() }
        }
    }

    // MARK: Safety copies — one a day, 30 kept, each read back before it counts

    private func dailySafetyCopy() {
        let day = Store.stamp().prefix(10)
        let url = copiesURL.appendingPathComponent("Daily " + day + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !file.holdsNothing else { return }
        guard writeCopy(to: url) else { return }
        let old = ((try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(30)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    @discardableResult
    private func writeCopy(to url: URL) -> Bool {
        guard let payload = try? file.encoded() else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back and decoded, with the same number of records.
        guard let back = try? Data(contentsOf: url), let decoded = try? LibraryFile.decode(back), decoded == file else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        return true
    }

    /// The safety copies on this device, newest first.
    var safetyCopies: [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// Everything as it was in a safety copy, in a form that HOLDS on every device: each restored record is stamped
    /// "now", and what exists now but not in the copy is removed with a tombstone. The current state is copied first.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard !isSample, let raw = try? Data(contentsOf: url), let copy = try? LibraryFile.decode(raw) else { return false }
        if !file.holdsNothing, let bytes = try? file.encoded() {
            try? bytes.write(to: copiesURL.appendingPathComponent("Before restore " + Store.stamp() + ".json"), options: .atomic)
        }
        file = LibraryFile.restored(copy: copy, current: file)
        if fileState == .damaged { sharedLoaded = true; fileState = .ready }   // the person chose what the file shall hold
        saveNow()
        return true
    }

    /// "2026-11-30T14.05.09" — a moment that is safe in a file name.
    private static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }
}

/// Tells the store when the shared file changes — written by another device through iCloud.
final class FileWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let query = NSMetadataQuery()
    /// True once iCloud has answered what exists in the app's folder.
    private(set) var cloudListIsKnown = false
    /// True when iCloud's list holds the file (whether or not it is on this device).
    private(set) var cloudHasFile = false

    init(url: URL, inCloud: Bool, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if inCloud {
            query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
            query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, url.lastPathComponent)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidFinishGathering, object: query)
            DispatchQueue.main.async { self.query.start() }
        }
    }
    deinit { NSFileCoordinator.removeFilePresenter(self); query.stop() }
    func presentedItemDidChange() { changed() }
    /// 0.16.2: iCloud reports every bit of upload and download progress. Before, each report asked iCloud to fetch
    /// the file again (a waiting call to iCloud on the main thread) and re-read the whole file twice — a loop that kept
    /// iCloud and the app busy after every dictation. Now: fetch only when the file is not current, and re-read at
    /// most once per second however many reports arrive.
    private var lookPending = false
    @objc private func queryUpdated() {
        cloudListIsKnown = true
        cloudHasFile = query.resultCount > 0
        guard !lookPending else { return }
        lookPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self else { return }
            self.lookPending = false
            if let url = self.presentedItemURL,
               (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus != .current {
                try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            }
            self.changed()
        }
    }
}
