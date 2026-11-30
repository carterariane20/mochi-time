import AppKit

/// Click sounds of the app itself (the "Âm thanh bật/tắt" switch). Ring tones (timer, alarm, "Thử chuông")
/// are not here: they always ring and use `TimerStore.ring`.
enum UISoundEvent: CaseIterable {
    case soundToggleOff, soundToggleOn
    case tabSwitch, tabStep, arrowStep, selectCard
    case addOpen, addConfirm, dialogCancel, chipSelect, stepper
    case deletePopup, deleteConfirm, deleteCancel
    case timerStart, timerPause, timerReset
    case alarmOn, alarmOff, sleepToggle, menuOpen, resetWindow

    /// System sound, volume, priority. Names never overlap the ring tones (Glass, Hero, Ping).
    var spec: (name: String, volume: Float, priority: Int) {
        switch self {
        case .soundToggleOff: ("Tink", 0.5, 3)
        case .soundToggleOn: ("Pop", 0.5, 3)
        case .tabSwitch: ("Tink", 0.45, 1)
        case .tabStep: ("Morse", 0.4, 2)
        case .arrowStep: ("Tink", 0.3, 1)
        case .selectCard: ("Tink", 0.35, 1)
        case .addOpen: ("Pop", 0.45, 2)
        case .addConfirm: ("Bottle", 0.5, 3)
        case .dialogCancel: ("Morse", 0.35, 2)
        case .chipSelect: ("Tink", 0.3, 1)
        case .stepper: ("Tink", 0.25, 1)
        case .deletePopup: ("Funk", 0.45, 3)
        case .deleteConfirm: ("Frog", 0.5, 3)
        case .deleteCancel: ("Morse", 0.35, 2)
        case .timerStart: ("Pop", 0.45, 2)
        case .timerPause: ("Tink", 0.45, 2)
        case .timerReset: ("Bottle", 0.4, 2)
        case .alarmOn: ("Pop", 0.4, 2)
        case .alarmOff: ("Tink", 0.4, 2)
        case .sleepToggle: ("Purr", 0.4, 2)
        case .menuOpen: ("Tink", 0.3, 1)
        case .resetWindow: ("Tink", 0.4, 1)
        }
    }
}

@MainActor
enum UISound {
    static let minGap = 0.05          // seconds between two sounds (same event, or a weaker one right after)
    static let maxAtOnce = 3

    /// Mirrors `TimerStore.soundOn`.
    static var enabled = true
    /// A ring screen is in front: UI clicks must not talk over the ring tone.
    static var ringShowing = false
    /// False in self-tests: nothing is loaded or played.
    static var live = true

    private static var pool: [String: [NSSound]] = [:]
    private static var lastByEvent: [UISoundEvent: Double] = [:]
    private static var lastAny = -1.0
    private static var lastPriority = 0

    /// A sound is loaded the first time it is needed; a second copy is made only when a quick repeat has to overlap
    /// the first, so sounds that are never heard (or never repeated) take no memory.
    private static func voices(_ name: String) -> [NSSound] {
        if pool[name] == nil { pool[name] = NSSound(named: NSSound.Name(name)).map { [$0] } ?? [] }
        if let first = pool[name]?.first, pool[name]!.count < 2, first.isPlaying, let copy = first.copy() as? NSSound {
            pool[name]!.append(copy)
        }
        return pool[name] ?? []
    }

    /// Self-tests watch which sounds pass the switch (they do not play).
    static var onRequest: ((UISoundEvent) -> Void)?

    static func play(_ event: UISoundEvent) {
        guard enabled, !ringShowing else { return }
        onRequest?(event)
        guard live else { return }
        let spec = event.spec
        // A sound with no free copy is dropped before it is counted by the rate limits.
        // (the stepper click repeats while a button is held: it cuts its own previous click instead of being dropped)
        let voices = voices(spec.name)
        guard let free = voices.first(where: { !$0.isPlaying }) ?? (event == .stepper ? voices.first : nil) else { return }
        if free.isPlaying { free.stop() }
        let playing = pool.values.reduce(0) { $0 + $1.count(where: \.isPlaying) }
        guard admit(event, now: ProcessInfo.processInfo.systemUptime, playing: playing) else { return }
        free.volume = spec.volume
        free.play()
    }

    /// The "Âm thanh bật/tắt" button. Switching off: click first, while sounds are still on.
    /// Switching on: click once they are. Off means silent, so there is no click after switching off.
    static func toggleSwitch(isOn: Bool, set: (Bool) -> Void) {
        if isOn { play(.soundToggleOff); set(false) }
        else { set(true); play(.soundToggleOn) }
    }

    /// Rate limits. A sound is dropped when the same event played within `minGap`, when a weaker or equal event
    /// follows another within `minGap` (one click raising two events keeps the stronger), or when `maxAtOnce` are playing.
    static func admit(_ event: UISoundEvent, now: Double, playing: Int) -> Bool {
        let priority = event.spec.priority
        if let last = lastByEvent[event], now - last < minGap { return false }
        if now - lastAny < minGap, priority <= lastPriority { return false }
        if playing >= maxAtOnce { return false }
        lastByEvent[event] = now
        lastAny = now
        lastPriority = priority
        return true
    }

    static func resetLimits() { lastByEvent = [:]; lastAny = -1; lastPriority = 0 }
}

#if DEV
/// Plain-text checks for the click-sound rate limits (nothing is played).
enum UISoundSelfTest {
    @MainActor static func run() -> Bool {
        var failed = 0
        func check(_ name: String, _ ok: Bool) {
            print((ok ? "PASS " : "FAIL ") + name)
            if !ok { failed += 1 }
        }
        UISound.resetLimits()
        check("âm đầu tiên được phát", UISound.admit(.tabSwitch, now: 100.0, playing: 0))
        check("cùng âm trong 50ms bị bỏ (giữ phím)", !UISound.admit(.tabSwitch, now: 100.03, playing: 0))
        check("cùng âm sau 50ms được phát", UISound.admit(.tabSwitch, now: 100.06, playing: 0))
        UISound.resetLimits()
        check("âm mạnh đi trước", UISound.admit(.deleteConfirm, now: 200.0, playing: 0))
        check("âm yếu ngay sau bị bỏ (một click hai sự kiện)", !UISound.admit(.dialogCancel, now: 200.02, playing: 1))
        UISound.resetLimits()
        check("âm yếu rồi âm mạnh trong 50ms: giữ âm mạnh", UISound.admit(.selectCard, now: 300.0, playing: 0) && UISound.admit(.addConfirm, now: 300.02, playing: 1))
        UISound.resetLimits()
        check("đang phát 3 âm thì bỏ âm thứ 4", !UISound.admit(.addOpen, now: 400.0, playing: UISound.maxAtOnce))
        check("2 âm đang phát vẫn cho thêm", UISound.admit(.addOpen, now: 401.0, playing: UISound.maxAtOnce - 1))
        UISound.resetLimits()
        var heard: [UISoundEvent] = []
        UISound.onRequest = { heard.append($0) }
        UISound.enabled = false
        UISound.play(.tabSwitch)
        check("tắt âm: không có âm nào được yêu cầu", heard.isEmpty)
        UISound.enabled = true
        UISound.ringShowing = true
        UISound.play(.tabSwitch)
        check("đang hiện màn hình chuông: âm click im lặng", heard.isEmpty)
        UISound.ringShowing = false
        UISound.play(.tabSwitch)
        check("bật âm: âm được yêu cầu (self-test không phát thật)", heard == [.tabSwitch])
        heard = []
        UISound.toggleSwitch(isOn: true) { UISound.enabled = $0 }
        check("bấm 'Âm thanh bật': kêu một tiếng rồi tắt", heard == [.soundToggleOff] && !UISound.enabled)
        heard = []
        UISound.play(.tabSwitch)
        check("sau khi tắt: im lặng", heard.isEmpty)
        UISound.toggleSwitch(isOn: false) { UISound.enabled = $0 }
        check("bấm 'Âm thanh tắt': bật lại và kêu một tiếng", heard == [.soundToggleOn] && UISound.enabled)
        UISound.onRequest = nil
        check("mọi âm UI không trùng nhạc chuông (Glass, Hero, Ping)",
              UISoundEvent.allCases.allSatisfy { !["Glass", "Hero", "Ping"].contains($0.spec.name) })
        check("nhạc chuông cũ vẫn có trong bảng (tên đã lưu trong file)", ["Chuông nhẹ", "Gà gáy", "Piano"].allSatisfy { RingTones.files[$0] != nil })
        check("chuông không nằm trong âm UI", Set(RingTones.files.values.map(\.fallback)).isDisjoint(with: Set(UISoundEvent.allCases.map { $0.spec.name })))
        if Bundle.main.bundlePath.hasSuffix(".app") {
            check("đủ file nhạc chuông trong app", RingTones.missingFiles().isEmpty)
            check("mỗi nhạc chuông dài 5–15 giây", RingTones.files.keys.allSatisfy { (5...15).contains(RingTones.duration($0)) })
        }
        print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
        return failed == 0
    }
}
#endif
