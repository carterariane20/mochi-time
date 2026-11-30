import SwiftUI
import AppKit

@main
struct MochiTimeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var timers = TimerStore()
    @StateObject private var world = WorldStore()
    @StateObject private var countdown = CountdownStore()
    @StateObject private var alarms = AlarmStore()
    @StateObject private var clock = MenuBarClock()

    init() {
        MochiFont.register()
                #if DEV
        // `MochiTime --selftest` checks the countdown date logic, prints PASS/FAIL per case and quits.
        if CommandLine.arguments.contains("--selftest") {
            setvbuf(stdout, nil, _IOLBF, 0)   // keep the PASS lines even if a check crashes
            MainActor.assumeIsolated { UISound.live = false; Lang.shared.persists = false; Lang.shared.current = .vi }   // the other self-tests expect Vietnamese
            let countdownOK = CountdownSelfTest.run()
            let alarmOK = MainActor.assumeIsolated { AlarmSelfTest.run() }
            let engineOK = MainActor.assumeIsolated { AlarmEngineSelfTest.run() }
            let soundOK = MainActor.assumeIsolated { UISoundSelfTest.run() }
            let langOK = MainActor.assumeIsolated { LangSelfTest.run() }
            exit(countdownOK && alarmOK && engineOK && soundOK && langOK ? 0 : 1)
        }
        #endif
        DevSnapshot.scheduleIfRequested()
        #if DEV
        // Dev hooks: `MOCHI_ICONSET=<dir>` writes the app iconset and quits.
        if let dir = DevEnv.vars["MOCHI_ICONSET"] {
            MainActor.assumeIsolated { AppIconView.writeIconset(to: dir) }
            exit(0)
        }
        #endif
    }

    var body: some Scene {
        Window("Mochi Time", id: "main") {
            RootView()
                .environmentObject(timers)
                .environmentObject(world)
                .environmentObject(countdown)
                .environmentObject(alarms)
                .frame(minWidth: 820, minHeight: 760)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: WindowMetrics.width, height: WindowMetrics.height)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(tr("Về Mochi Time", "About Mochi Time")) { AboutWindow.show() }
            }
        }

        MenuBarExtra {
            MenuBarPanel(clock: clock)
                .environmentObject(timers)
                .environmentObject(countdown)
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
    }
}

/// Quitting while alarms are on means they will not ring: ask first (⌘Q, the menu bar's "Thoát", the Dock).
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Closing the window (red button) leaves only the menu-bar item: the Dock icon goes away until the window is opened again.
    func applicationDidFinishLaunching(_ notification: Notification) {
        AboutWindow.model.autoCheckIfDue()
        let nc = NotificationCenter.default
        nc.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { note in
            guard let w = note.object as? NSWindow, w.title == "Mochi Time" else { return }
            MainActor.assumeIsolated { NSApp.setActivationPolicy(.accessory) }
        }
        nc.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            guard let w = note.object as? NSWindow, w.title == "Mochi Time" else { return }
            MainActor.assumeIsolated { NSApp.setActivationPolicy(.regular) }
        }
    }

    func applicationDidResignActive(_ notification: Notification) { RingTones.stopPreview() }

    func applicationWillTerminate(_ notification: Notification) {
        RingTones.stop()
        AlarmStore.current?.clearNotifications()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let n = AlarmStore.current?.enabledCount, n > 0 else { return .terminateNow }
        if QuitConfirmPanel.isShowing { return .terminateCancel }   // ⌘Q pressed again: the question is already up
        QuitConfirmPanel.present(count: n) { quit in NSApp.reply(toApplicationShouldTerminate: quit) }
        return .terminateLater
    }
}

/// Lives as long as the app does (even with the window closed): brings the window back when a timer finishes
/// or an alarm rings, so the "time's up" screen can be dismissed and the ring does not go on unseen.
struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Image(nsImage: MenuBarIcon.image)
            .accessibilityLabel("Mochi Time")
            .onReceive(NotificationCenter.default.publisher(for: .timerFinished)) { _ in bringWindowBack() }
            .onReceive(NotificationCenter.default.publisher(for: .alarmRinging)) { _ in bringWindowBack() }
    }

    private func bringWindowBack() {
        NSApp.setActivationPolicy(.regular)
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}

enum WindowMetrics {
    static let width: CGFloat = 920
    static let height: CGFloat = 1000
}

extension AppTab {
    var theme: TabTheme {
        switch self {
        case .world: .world
        case .countdown: .countdown
        case .timer: .timer
        case .alarm: .alarm
        }
    }

    var logoPose: String {
        switch self {
        case .world: "flight"
        case .countdown: "birthday"
        case .timer: "tea-logo"
        case .alarm: "sleep"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var timers: TimerStore
    @EnvironmentObject var world: WorldStore
    @EnvironmentObject var countdown: CountdownStore
    @EnvironmentObject var alarms: AlarmStore

    @State private var addAlarm = DevSnapshot.demo == "add"
    @State private var editAlarm: AlarmItem?
    @State private var tab: AppTab = DevSnapshot.tab ?? .world
    @State private var addCity = false
    @State private var addEvent = false
    @State private var editEvent: CountEvent?
    @State private var pendingDelete: PendingDelete?
    @State private var addTimer = false
    @State private var editTimer: TimerItem?

    var body: some View {
        let theme = tab.theme
        ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar(theme)
                navBar(theme)
                // Narrow windows scroll the tab sideways instead of widening the top bars.
                GeometryReader { geo in
                  ScrollView(.horizontal, showsIndicators: false) {
                    Group {
                switch tab {
                case .world: WorldView(store: world, showAdd: $addCity)
                case .countdown:
                    CountdownView(store: countdown, add: { editEvent = nil; addEvent = true },
                                  edit: { editEvent = $0; addEvent = true })
                case .timer: TimerTab(theme: theme, editing: $editTimer, adding: $addTimer)
                case .alarm:
                    AlarmTab(theme: theme, add: { editAlarm = nil; addAlarm = true },
                             edit: { editAlarm = $0; addAlarm = true })
                }
                    }
                    .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                  }
                }
            }
            .ignoresSafeArea(.container, edges: .top)
            .disabled(overlayShown)                 // keyboard focus and VoiceOver stay inside the dialog in front
            .accessibilityHidden(overlayShown)
            if addCity { AddCityDialog(store: world, isPresented: $addCity) }
            if addEvent { AddEventDialog(store: countdown, editing: editEvent, isPresented: $addEvent) }
            if let p = pendingDelete {
                DeleteConfirmOverlay(pending: p) { pendingDelete = nil }.id(p.id)
            }
            if addAlarm { AddAlarmDialog(editing: editAlarm, isPresented: $addAlarm) }
            if let entry = timers.doneQueue.first {
                DoneView(entry: entry, theme: .timer).transition(.opacity)
            }
            if let ring = alarms.ringQueue.first {
                AlarmRingView(entry: ring).transition(.opacity)
            }
        }
        .background(shortcuts)
        .onAppear { if DevEnv.vars["MOCHI_SHOW_DELETE"] != nil { DispatchQueue.main.async { requestDeleteSelected() } } }
        .environment(\.requestDelete) { if pendingDelete == nil { pendingDelete = $0 } }
        .onChange(of: ringScreenShown, initial: true) { _, shown in UISound.ringShowing = shown }
        .onChange(of: tab) { RingTones.stopPreview() }
        .onChange(of: timers.selectedID) { RingTones.stopPreview() }
        .onChange(of: alarms.selectedID) { RingTones.stopPreview() }
        .sheet(isPresented: $addTimer) { AddTimerSheet(theme: .timer, existing: nil) }
        .sheet(item: $editTimer) { AddTimerSheet(theme: .timer, existing: $0) }
    }

    private var overlayShown: Bool {
        addCity || addEvent || addAlarm || pendingDelete != nil || !timers.doneQueue.isEmpty || !alarms.ringQueue.isEmpty
    }

    private var ringScreenShown: Bool { !timers.doneQueue.isEmpty || !alarms.ringQueue.isEmpty }

    /// ←/→ move the selected card of the current tab. Silent at either end, where nothing moves.
    private func moveSelection(_ step: Int) {
        func next<ID: Equatable>(_ ids: [ID], _ current: ID?) -> ID? {
            guard !ids.isEmpty else { return nil }
            let i = ids.firstIndex { $0 == current } ?? 0
            return ids[max(0, min(ids.count - 1, i + step))]
        }
        var moved = false
        func move<ID: Equatable>(_ ids: [ID], _ current: ID?, _ set: (ID?) -> Void) {
            let to = next(ids, current)
            moved = to != current
            set(to)
        }
        switch tab {
        case .world: move(world.cities.map(\.id), world.selected?.id) { world.selectedID = $0 }
        case .countdown: move(countdown.sorted().map(\.id), countdown.selected?.id) { countdown.selectedID = $0 }
        case .timer: move(timers.items.map(\.id), timers.selected?.id) { timers.selectedID = $0 }
        case .alarm: move(alarms.sorted.map(\.id), alarms.selected?.id) { alarms.selectedID = $0 }
        }
        if moved { UISound.play(.arrowStep) }
    }

    /// Delete / ⌫ with a card selected: ask before deleting it. Nothing happens when the tab has no cards.
    private func requestDeleteSelected() {
        guard pendingDelete == nil else { return }
        switch tab {
        case .world: if let c = world.selected { pendingDelete = world.deleteRequest(c) }
        case .countdown: if let e = countdown.selected { pendingDelete = countdown.deleteRequest(e) }
        case .timer: if let t = timers.selected { pendingDelete = timers.deleteRequest(t) }
        case .alarm: if let a = alarms.selected { pendingDelete = alarms.deleteRequest(a) }
        }
    }

    private func switchTab(_ t: AppTab, _ event: UISoundEvent = .tabSwitch) {
        guard t != tab else { return }
        UISound.play(event)
        tab = t
    }

    /// ⌘←/⌘→: previous / next tab, no wrap-around.
    private func stepTab(_ step: Int) {
        let all = AppTab.allCases
        guard let i = all.firstIndex(of: tab), all.indices.contains(i + step) else { return }
        switchTab(all[i + step], .tabStep)
    }

    /// ⌘1–⌘4 switch tab, ⌘←/⌘→ step through the tabs, ⌘N adds an item to the current tab. Off while a dialog or a ring screen is in front.
    private var shortcuts: some View {
        let blocked = addCity || addEvent || addAlarm || pendingDelete != nil || addTimer || editTimer != nil
            || !timers.doneQueue.isEmpty || !alarms.ringQueue.isEmpty
        return ZStack {
            ForEach(Array(AppTab.allCases.enumerated()), id: \.offset) { i, t in
                Button(t.title) { switchTab(t) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
            Button(tr("Thêm mới", "Add new")) {
                UISound.play(.addOpen)
                switch tab {
                case .world: addCity = true
                case .countdown: editEvent = nil; addEvent = true
                case .timer: addTimer = true
                case .alarm: editAlarm = nil; addAlarm = true
                }
            }
            .keyboardShortcut("n", modifiers: .command)
            Button(tr("Xóa thẻ", "Delete card")) { requestDeleteSelected() }.keyboardShortcut(.delete, modifiers: [])
            Button(tr("Xóa thẻ (Delete)", "Delete card (Delete)")) { requestDeleteSelected() }.keyboardShortcut(.deleteForward, modifiers: [])
            Button(tr("Thẻ trước", "Previous card")) { moveSelection(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button(tr("Thẻ sau", "Next card")) { moveSelection(1) }.keyboardShortcut(.rightArrow, modifiers: [])
            Button(tr("Tab trước", "Previous tab")) { stepTab(-1) }.keyboardShortcut(.leftArrow, modifiers: .command)
            Button("Tab sau") { stepTab(1) }.keyboardShortcut(.rightArrow, modifiers: .command)
        }
        .disabled(blocked)
        .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
    }

    private func topBar(_ theme: TabTheme) -> some View {
        HStack {
            Spacer()
            Button(action: { UISound.play(.resetWindow); resetWindowSize() }) {
                HStack(spacing: 5) {
                    ResetArrowsIcon(color: theme.head)
                    Text("100%").font(MochiFont.nunito(12, 800))
                }
                .foregroundStyle(theme.head)
                .padding(.leading, 9).padding(.trailing, 11)
                .frame(height: 24)
                .background(Capsule().fill(theme.accent.opacity(0.24)))
            }
            .buttonStyle(.plain)
            .help(tr("Về kích thước 920×1000", "Reset to 920×1000"))
        }
        .padding(.horizontal, 20).padding(.top, 20)
        .frame(height: 44, alignment: .top)
        .background(TrafficLightPlacement())
    }

    private func navBar(_ theme: TabTheme) -> some View {
        HStack(spacing: 10) {
            MochiLogo(pose: tab.logoPose)
            HStack(spacing: 4) {
                ForEach(AppTab.allCases, id: \.self) { t in
                    NavButton(title: t.title, active: t == tab, theme: theme) { switchTab(t) }
                }
            }
            Spacer()
            HStack(spacing: 2) {
                NavButton(title: timers.soundOn ? tr("Âm thanh bật", "Sound on") : tr("Âm thanh tắt", "Sound off"), barAfter: true, theme: theme) {
                    UISound.toggleSwitch(isOn: timers.soundOn) { timers.soundOn = $0 }
                }
                switch tab {
                case .world: NavButton(title: tr("Thành phố", "City"), barAfter: true, theme: theme) { UISound.play(.addOpen); addCity = true }
                case .countdown: NavButton(title: tr("Thêm sự kiện", "Add event"), barAfter: true, theme: theme) { UISound.play(.addOpen); editEvent = nil; addEvent = true }
                case .timer: NavButton(title: tr("Thêm hẹn giờ", "Add timer"), barAfter: true, theme: theme) { UISound.play(.addOpen); addTimer = true }
                case .alarm: NavButton(title: tr("Thêm báo thức", "Add alarm"), barAfter: true, theme: theme) { UISound.play(.addOpen); editAlarm = nil; addAlarm = true }
                }
            }
        }
        .padding(.horizontal, 22).padding(.top, 10)
    }

    /// "100%" only restores the design size; any other size is the user's drag.
    private func resetWindowSize() {
        guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) else { return }
        window.setContentSize(NSSize(width: WindowMetrics.width, height: WindowMetrics.height))
    }
}
