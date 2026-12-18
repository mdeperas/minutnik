import Foundation

@MainActor
struct AppEnvironment {
    let version: AppVersion
    let clock: SessionClock
    let signals: SignalPlayer
    let notifier: PhaseNotifier
    let audioEvents: AudioSessionEvents
    let catalog: Result<ExerciseCatalog, Error>
    let haptics: HapticPlayer
    let figures: FigureCatalog?
    let music: MusicPlayer
    let settings: UserDefaults
    var about: Result<ReadingText, Error> = .failure(ReadingTextError.missingFile)
    var launchSky: Duration = .zero
    var legacyHistoryFile: URL?

    static var current: AppEnvironment {
        #if targetEnvironment(simulator)
        if let simulated = SimulatedEnvironment.fromLaunch() { return simulated }
        #endif
        return production
    }

    static var production: AppEnvironment {
        AppEnvironment(
            version: AppVersion(), clock: SystemClock(), signals: ToneSignalPlayer(), notifier: LocalPhaseNotifier(),
            audioEvents: SystemAudioSessionEvents(),
            catalog: Result { try ExerciseCatalog.bundled() },
            haptics: CoreHapticPlayer(),
            figures: FigureCatalog.bundled(),
            music: LoopMusicPlayer(),
            settings: .standard,
            about: Result { try ReadingText.bundled() },
            launchSky: .seconds(1.4),
            legacyHistoryFile: URL.applicationSupportDirectory.appendingPathComponent("historia.json")
        )
    }

    var musicTrack: MusicTrack {
        get { MusicTrack(stored: settings.string(forKey: MusicTrack.defaultsKey)) }
        nonmutating set { settings.set(newValue.rawValue, forKey: MusicTrack.defaultsKey) }
    }

    var palette: Palette {
        get { Palette(stored: settings.string(forKey: Palette.defaultsKey)) }
        nonmutating set { settings.set(newValue.rawValue, forKey: Palette.defaultsKey) }
    }

    func cancelAlertsOfKilledSession() {
        notifier.cancelAll()
        Log.session.notice("start apki: zaległe banery skasowane")
    }

    func removeLegacyHistory() {
        guard let legacyHistoryFile, FileManager.default.fileExists(atPath: legacyHistoryFile.path) else { return }
        do {
            try FileManager.default.removeItem(at: legacyHistoryFile)
            Log.session.notice("start apki: stara historia skasowana")
        } catch {
            Log.session.error("kasowanie starej historii: \(error.localizedDescription, privacy: .public)")
        }
    }

    func makeSession(_ set: ExerciseSet) -> SessionModel {
        SessionModel(set: set, clock: clock, signals: signals, notifier: notifier, audioEvents: audioEvents, haptics: haptics, figures: figures,
                     music: music, musicTrack: musicTrack)
    }
}
