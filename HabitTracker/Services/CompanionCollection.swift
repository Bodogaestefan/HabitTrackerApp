import Combine
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import SwiftUI
import UIKit

/// A companion in the user's collection.
struct CollectedCompanion: Codable, Identifiable, Equatable {
    /// A stretch of time this companion was the current one. `end` is nil while it still is.
    struct Period: Codable, Equatable {
        var start: Date
        var end: Date?
    }

    let id: UUID
    /// Its number in the collection, like a Pokédex entry. Sprout is always No. 1; numbers are never reused.
    let number: Int
    var name: String
    var speciesTitle: String
    var subject: String
    var motto: String
    var appearance: String
    let isSprout: Bool
    var isCutout: Bool
    let collectedAt: Date
    var periods: [Period]
    /// Card color (red, green, blue), taken from the artwork.
    var tint: [Double]

    var character: CustomCharacterData {
        CustomCharacterData(name: name, speciesTitle: speciesTitle, subject: subject, motto: motto, appearance: appearance)
    }

    var tintColor: Color {
        Color(red: tint[safe: 0] ?? 0.4, green: tint[safe: 1] ?? 0.7, blue: tint[safe: 2] ?? 0.6)
    }

    var numberLabel: String {
        "No. " + String(format: "%03d", number)
    }

    mutating func apply(_ character: CustomCharacterData) {
        name = character.name
        speciesTitle = character.speciesTitle
        subject = character.subject
        motto = character.motto
        appearance = character.appearance
    }
}

/// Every companion the user has collected. Each one keeps its artwork in its own folder in the app group;
/// choosing one copies it into the current-companion slot (`CustomCharacterManager` / `CompanionStore`),
/// which is what the home screen and widget read.
@MainActor
final class CompanionCollection: ObservableObject {
    static let shared = CompanionCollection()

    @Published private(set) var companions: [CollectedCompanion] = []
    @Published private(set) var activeID: UUID?

    private struct Index: Codable {
        var companions: [CollectedCompanion]
        var activeID: UUID?
        var nextNumber: Int
        var sproutVersion: Int
    }

    private var nextNumber = 1
    private var sproutVersion = 0
    private var thumbnailCache: [String: UIImage] = [:]

    private init() {}

    var active: CollectedCompanion? { companions.first { $0.id == activeID } }
    var sprout: CollectedCompanion? { companions.first(where: \.isSprout) }

    func companion(_ id: UUID) -> CollectedCompanion? {
        companions.first { $0.id == id }
    }

    // MARK: - Setup

    /// Loads the collection, makes sure Sprout is in it with up-to-date artwork, brings in a companion
    /// designed before collections existed, and makes sure one companion is chosen.
    func setUp() {
        let hadIndex = load()

        if sprout == nil {
            // Keep a name the user gave Sprout before collections existed.
            var character = DefaultCompanion.character
            if CompanionStore.isDefault, let name = CompanionStore.name {
                character.name = name
            }
            let entry = CollectedCompanion(
                id: UUID(), number: 1, name: character.name, speciesTitle: character.speciesTitle,
                subject: character.subject, motto: character.motto, appearance: character.appearance,
                isSprout: true, isCutout: true, collectedAt: .now, periods: [], tint: DefaultCompanion.tint
            )
            companions.insert(entry, at: 0)
            nextNumber = max(nextNumber, 2)
            sproutVersion = 0
        }

        if sproutVersion != DefaultCompanion.version, let sprout {
            let art = DefaultCompanion.renderArtwork()
            writeArtwork(art.artwork, blinks: art.blinks, for: sprout.id)
            sproutVersion = DefaultCompanion.version
            if activeID == sprout.id {
                writeCurrentSlot(sprout)
            }
        }

        if !hadIndex, CompanionStore.name != nil, !CompanionStore.isDefault,
           let character = CustomCharacterManager.shared.loadCharacter(),
           let artwork = CustomCharacterManager.shared.loadArtwork() {
            let imported = makeEntry(character, artwork: artwork, collectedAt: .now)
            companions.append(imported)
            activeID = imported.id
            startPeriod(for: imported.id)
        }

        removeDesignedBlinks()

        if active == nil, let sprout {
            activeID = sprout.id
            startPeriod(for: sprout.id)
            writeCurrentSlot(sprout)
        }
        persist()
    }

    // MARK: - Changes

    /// Adds a newly designed companion and makes it the current one.
    @discardableResult
    func add(_ character: CustomCharacterData, artwork: CompanionArtwork) -> CollectedCompanion {
        let entry = makeEntry(character, artwork: artwork, collectedAt: .now)
        companions.append(entry)
        persist()
        choose(entry.id)
        return entry
    }

    /// Makes a companion the one on the home screen.
    func choose(_ id: UUID) {
        guard id != activeID, let entry = companion(id) else { return }
        endPeriod()
        activeID = id
        startPeriod(for: id)
        persist()
        writeCurrentSlot(entry)
        WidgetRefresher.reloadAll()
    }

    /// Saves edits made to the current companion in the studio. `artwork` is nil when only details changed.
    func updateCurrent(_ character: CustomCharacterData, artwork: CompanionArtwork?) {
        guard let id = activeID, let index = companions.firstIndex(where: { $0.id == id }) else { return }
        companions[index].apply(character)
        if let artwork {
            writeArtwork(artwork, blinks: [:], for: id)
            companions[index].isCutout = artwork.isCutout
            if let pose = artwork.pose(for: .content) {
                companions[index].tint = Self.cardTint(for: pose)
            }
            writeCurrentSlot(companions[index])
        } else {
            CustomCharacterManager.shared.save(character: character)
        }
        persist()
        WidgetRefresher.reloadAll()
    }

    func rename(_ id: UUID, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let index = companions.firstIndex(where: { $0.id == id }) else { return }
        companions[index].name = name
        persist()
        if id == activeID {
            CustomCharacterManager.shared.save(character: companions[index].character)
            WidgetRefresher.reloadAll()
        }
    }

    /// Removes a designed companion. Sprout always stays; removing the current companion brings Sprout back.
    func remove(_ id: UUID) {
        guard let entry = companion(id), !entry.isSprout else { return }
        if id == activeID, let sprout {
            choose(sprout.id)
        }
        companions.removeAll { $0.id == id }
        if let folder = folder(for: id) {
            try? FileManager.default.removeItem(at: folder)
        }
        thumbnailCache = thumbnailCache.filter { !$0.key.hasPrefix(id.uuidString) }
        persist()
    }

    // MARK: - Artwork

    func pose(of id: UUID, mood: CompanionMood) -> UIImage? {
        for file in [Self.poseFile(mood), Self.poseFile(.content)] {
            if let url = folder(for: id)?.appendingPathComponent(file),
               let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                return image
            }
        }
        return nil
    }

    func blink(of id: UUID, mood: CompanionMood) -> UIImage? {
        guard let url = folder(for: id)?.appendingPathComponent(Self.blinkFile(mood)),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    /// A small copy of the normal pose for collection cards.
    func thumbnail(of id: UUID) -> UIImage? {
        let key = id.uuidString
        if let cached = thumbnailCache[key] { return cached }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 420
        ] as CFDictionary
        guard let url = folder(for: id)?.appendingPathComponent(Self.poseFile(.content)),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let thumbnail = UIImage(cgImage: image)
        thumbnailCache[key] = thumbnail
        return thumbnail
    }

    // MARK: - Stats

    /// The calendar days this companion has been the current one.
    func daysTogether(_ companion: CollectedCompanion) -> Set<Date> {
        let calendar = Calendar.current
        var days = Set<Date>()
        for period in companion.periods {
            var day = calendar.startOfDay(for: period.start)
            let last = calendar.startOfDay(for: period.end ?? .now)
            while day <= last {
                days.insert(day)
                day = calendar.date(byAdding: .day, value: 1, to: day)!
            }
        }
        return days
    }

    /// How many times a habit was completed for the day while this companion was the current one.
    func habitsCompleted(with companion: CollectedCompanion, habits: [Habit]) -> Int {
        let days = daysTogether(companion)
        let calendar = Calendar.current
        return habits.reduce(0) { total, habit in
            let counts = Dictionary(grouping: habit.logs) { calendar.startOfDay(for: $0.completedOn) }.mapValues(\.count)
            return total + counts.filter { days.contains($0.key) && $0.value >= max(habit.targetCount, 1) }.count
        }
    }

    // MARK: - Storage

    private var rootFolder: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: SharedModelContainer.appGroupID)?
            .appendingPathComponent("Companions", isDirectory: true)
    }

    private func folder(for id: UUID) -> URL? {
        rootFolder?.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    private static func poseFile(_ mood: CompanionMood) -> String { "pose_\(mood.rawValue).png" }
    private static func blinkFile(_ mood: CompanionMood) -> String { "blink_\(mood.rawValue).png" }

    /// Returns false if there was no saved collection yet.
    private func load() -> Bool {
        guard let url = rootFolder?.appendingPathComponent("collection.json"),
              let data = try? Data(contentsOf: url),
              let index = try? JSONDecoder().decode(Index.self, from: data) else { return false }
        companions = index.companions
        activeID = index.activeID
        nextNumber = index.nextNumber
        sproutVersion = index.sproutVersion
        return true
    }

    private func persist() {
        guard let root = rootFolder else { return }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let index = Index(companions: companions, activeID: activeID, nextNumber: nextNumber, sproutVersion: sproutVersion)
        if let data = try? JSONEncoder().encode(index) {
            try? data.write(to: root.appendingPathComponent("collection.json"), options: .atomic)
        }
    }

    private func makeEntry(_ character: CustomCharacterData, artwork: CompanionArtwork, collectedAt: Date) -> CollectedCompanion {
        let id = UUID()
        writeArtwork(artwork, blinks: [:], for: id)
        let entry = CollectedCompanion(
            id: id, number: nextNumber, name: character.name, speciesTitle: character.speciesTitle,
            subject: character.subject, motto: character.motto, appearance: character.appearance,
            isSprout: false, isCutout: artwork.isCutout, collectedAt: collectedAt, periods: [],
            tint: artwork.pose(for: .content).map(Self.cardTint) ?? [0.4, 0.7, 0.6]
        )
        nextNumber += 1
        return entry
    }

    private func writeArtwork(_ artwork: CompanionArtwork, blinks: [CompanionMood: UIImage], for id: UUID) {
        guard let folder = folder(for: id) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for mood in CompanionMood.allCases {
            if let data = artwork.pose(for: mood)?.pngData() {
                try? data.write(to: folder.appendingPathComponent(Self.poseFile(mood)), options: .atomic)
            }
            let blinkURL = folder.appendingPathComponent(Self.blinkFile(mood))
            if let data = blinks[mood]?.pngData() {
                try? data.write(to: blinkURL, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: blinkURL)
            }
        }
        thumbnailCache[id.uuidString] = nil
    }

    /// Only Sprout blinks. Designed companions saved by an earlier version may have blink frames on disk;
    /// remove them, along with the current slot's when a designed companion is current.
    private func removeDesignedBlinks() {
        let fileManager = FileManager.default
        for companion in companions where !companion.isSprout {
            for mood in CompanionMood.allCases {
                if let url = folder(for: companion.id)?.appendingPathComponent(Self.blinkFile(mood)) {
                    try? fileManager.removeItem(at: url)
                }
            }
        }
        if let active, !active.isSprout {
            for mood in CompanionMood.allCases {
                if let url = CompanionStore.fileURL(named: CompanionStore.blinkFileName(for: mood)) {
                    try? fileManager.removeItem(at: url)
                }
            }
        }
    }

    /// Copies a companion into the current-companion slot read by the home screen and widget.
    private func writeCurrentSlot(_ entry: CollectedCompanion) {
        var poses: [CompanionMood: UIImage] = [:]
        var blinks: [CompanionMood: UIImage] = [:]
        for mood in CompanionMood.allCases {
            poses[mood] = pose(of: entry.id, mood: mood)
            blinks[mood] = blink(of: entry.id, mood: mood)
        }
        let manager = CustomCharacterManager.shared
        manager.save(character: entry.character)
        manager.saveArtwork(CompanionArtwork(poses: poses, isCutout: entry.isCutout), blinks: blinks, isDefault: entry.isSprout)
    }

    private func startPeriod(for id: UUID) {
        guard let index = companions.firstIndex(where: { $0.id == id }) else { return }
        companions[index].periods.append(.init(start: .now, end: nil))
    }

    private func endPeriod() {
        guard let id = activeID, let index = companions.firstIndex(where: { $0.id == id }),
              let last = companions[index].periods.indices.last, companions[index].periods[last].end == nil else { return }
        companions[index].periods[last].end = .now
    }

    /// A card color from the artwork's average color, kept bright and colorful enough to look good.
    private static func cardTint(for image: UIImage) -> [Double] {
        guard let input = CIImage(image: image) else { return [0.4, 0.7, 0.6] }
        let filter = CIFilter.areaAverage()
        filter.inputImage = input
        filter.extent = input.extent
        guard let output = filter.outputImage else { return [0.4, 0.7, 0.6] }
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(output, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                           format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        // The average includes transparent pixels, so undo the premultiplied alpha.
        let alpha = max(CGFloat(pixel[3]) / 255, 0.01)
        let color = UIColor(red: CGFloat(pixel[0]) / 255 / alpha, green: CGFloat(pixel[1]) / 255 / alpha,
                            blue: CGFloat(pixel[2]) / 255 / alpha, alpha: 1)
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0
        color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: nil)
        let tuned = UIColor(hue: hue, saturation: min(max(saturation, 0.35), 0.8), brightness: min(max(brightness, 0.7), 0.92), alpha: 1)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        tuned.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return [Double(red), Double(green), Double(blue)]
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
