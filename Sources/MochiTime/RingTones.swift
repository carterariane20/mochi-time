import AppKit

/// The melodies of timers and alarms (Resources/Sounds, made by tools/make-ringtones.py). They always ring:
/// the "Âm thanh bật/tắt" switch only covers click sounds (`UISound`).
@MainActor
enum RingTones {
    /// Tone name as saved in the data files -> (file in Resources/Sounds, system sound used if the file is missing).
    static let files: [String: (file: String, fallback: String)] = [
        "Chuông nhẹ": ("chuong-nhe", "Glass"),
        "Gà gáy": ("ga-gay", "Hero"),
        "Piano": ("piano", "Ping"),
    ]
    /// What the user reads for a saved tone name.
    static func label(_ key: String) -> String {
        switch key {
        case "Chuông nhẹ": return tr("Chuông nhẹ", "Soft chime")
        case "Gà gáy": return tr("Gà gáy", "Rooster")
        case "Im lặng": return tr("Im lặng", "Silent")
        default: return key
        }
    }
    static let gap = 1.5            // seconds of quiet between two plays of a ringing tone

    private static var cache: [String: NSSound] = [:]
    private static var current: NSSound?
    /// The current sound is a listen-through (chip, "Thử chuông"), not a real ring.
    private static var previewing = false
    private static var nextAllowed = Date.distantPast

    private static func sound(_ name: String) -> NSSound? {
        if let s = cache[name] { return s }
        guard let f = files[name] else { return nil }
        let url = Bundle.main.url(forResource: f.file, withExtension: "m4a", subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: f.file, withExtension: "m4a")
        let s = url.flatMap { NSSound(contentsOf: $0, byReference: true) } ?? NSSound(named: NSSound.Name(f.fallback))
        if let s { cache[name] = s }
        return s
    }

    /// Length of the tone in seconds (0 for "Im lặng" and unknown names).
    static func duration(_ name: String) -> TimeInterval { sound(name)?.duration ?? 0 }

    /// Every file is there (checked by the self-test).
    static func missingFiles() -> [String] {
        files.filter { Bundle.main.url(forResource: $0.value.file, withExtension: "m4a", subdirectory: "Sounds") == nil }
            .map(\.key).sorted()
    }

    /// Ring screen: plays the tone, and again after it ends plus `gap`. Called every tick; does nothing in between.
    static func loop(_ name: String, now: Date = Date()) {
        guard now >= nextAllowed, let s = sound(name) else { return }
        if current?.isPlaying == true { return }
        current = s
        previewing = false
        s.stop(); s.play()
        nextAllowed = now.addingTimeInterval(s.duration + gap)
    }

    /// One-off listen ("Thử chuông", choosing a chip): stops what plays and starts this tone from the top.
    static func preview(_ name: String) {
        stop()
        guard let s = sound(name) else { return }
        current = s
        previewing = true
        s.play()
    }

    /// Any other action in the app ends a listen-through at once; a real ring is left alone.
    static func stopPreview() { if previewing { stop() } }

    static var isPlaying: Bool { current?.isPlaying == true }

    /// The ring was answered (dismissed, snoozed, reset): silence at once, and the next ring starts right away.
    static func stop() {
        current?.stop()
        current = nil
        previewing = false
        nextAllowed = .distantPast
    }
}
