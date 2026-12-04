import AVFoundation
import AudioToolbox
import Combine
import CoreAudio

/// Listens to the microphone. It tells the teleprompter when you are speaking (by sound level) and hands every buffer
/// to whoever wants the audio itself, which is how "follow my words" gets it for speech recognition.
final class AudioMonitor: ObservableObject {
    @Published private(set) var isSpeaking = false
    /// True while the engine runs.
    @Published private(set) var isRunning = false
    /// macOS blocks the microphone for Notchy (denied or restricted in Privacy & Security).
    @Published private(set) var isDenied = false

    private let audioEngine = AVAudioEngine()
    private let silenceDurationToStop: TimeInterval = 0.6
    private var configurationObserver: NSObjectProtocol?
    private var defaultsObserver: NSObjectProtocol?

    /// Touched from the audio thread; guarded by `lock`.
    private let lock = NSLock()
    private var speechThreshold: Float = 0.04
    private var lastSpeechTime = Date.distantPast
    private var lastReportedSpeaking = false
    private var bufferHandler: ((AVAudioPCMBuffer) -> Void)?
    /// Monotonic capture session counter; invalidates queued `isSpeaking` updates after `stop()`.
    private var sessionID: UInt64 = 0
    /// True while the caller wants capture active; prevents an async permission grant from starting after `stop()`.
    private var wantsCapture = false

    init() {
        speechThreshold = Self.threshold()
        // The sensitivity slider writes to UserDefaults; pick the new value up without reading defaults on the audio thread.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            let value = Self.threshold()
            self.lock.withLock { self.speechThreshold = value }
        }
    }

    deinit {
        [configurationObserver, defaultsObserver].compactMap { $0 }.forEach(NotificationCenter.default.removeObserver)
    }

    /// Sensitivity 0–100 maps to a level threshold: high sensitivity, low threshold.
    private static func threshold() -> Float {
        let stored = UserDefaults.standard.object(forKey: NotchyKeys.micSensitivity) as? Double ?? 50
        let normalized = max(0, min(100, stored))
        return Float(0.08 - (normalized / 100) * 0.075)
    }

    /// Receives every microphone buffer on the audio thread while the engine runs. nil stops the feed.
    func setBufferHandler(_ handler: ((AVAudioPCMBuffer) -> Void)?) {
        lock.withLock { bufferHandler = handler }
    }

    func start() {
        wantsCapture = true
        guard !isRunning else { return }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            isDenied = false
            configureAndStart()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] allowed in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isDenied = !allowed
                    if allowed, self.wantsCapture {
                        self.configureAndStart()
                    }
                }
            }
        case .denied, .restricted:
            isDenied = true
        @unknown default:
            break
        }
    }

    func stop() {
        wantsCapture = false
        if let observer = configurationObserver {
            NotificationCenter.default.removeObserver(observer)
            configurationObserver = nil
        }
        lock.withLock {
            sessionID &+= 1
            lastReportedSpeaking = false
            lastSpeechTime = .distantPast
        }
        isSpeaking = false
        guard isRunning else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isRunning = false
    }

    /// Stop and start again, e.g. after picking another microphone.
    func restart() {
        let wasActive = isRunning || wantsCapture
        stop()
        if wasActive { start() }
    }

    private func configureAndStart() {
        guard !isRunning, wantsCapture else { return }
        let inputNode = audioEngine.inputNode
        selectPreferredDevice(on: inputNode)

        let format = inputNode.inputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else {
            AppLogger.error("The microphone has no usable input format")
            return
        }
        let activeSessionID: UInt64 = lock.withLock {
            sessionID &+= 1
            lastReportedSpeaking = false
            lastSpeechTime = .distantPast
            return sessionID
        }
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.process(buffer, sessionID: activeSessionID)
        }
        do {
            audioEngine.prepare()
            try audioEngine.start()
            isRunning = true
            observeConfigurationChanges()
        } catch {
            inputNode.removeTap(onBus: 0)
            AppLogger.error("Could not start the microphone: \(error)")
        }
    }

    /// Uses the microphone picked in Settings (or explicitly restores the current system default when empty).
    private func selectPreferredDevice(on inputNode: AVAudioInputNode) {
        guard let unit = inputNode.audioUnit else { return }
        let uid = UserDefaults.standard.string(forKey: NotchyKeys.preferredMicrophoneUID) ?? ""
        let resolvedID: AudioDeviceID? = uid.isEmpty
            ? AudioDeviceList.defaultInputDeviceID()
            : (AudioDeviceList.deviceID(for: uid) ?? AudioDeviceList.defaultInputDeviceID())
        guard var deviceID = resolvedID else { return }
        let status = AudioUnitSetProperty(
            unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
            &deviceID, UInt32(MemoryLayout<AudioDeviceID>.size))
        if status != noErr {
            AppLogger.error("Could not switch to the chosen microphone (\(status)); using the system default")
        }
    }

    /// Plugging in or removing a device reconfigures the engine and stops it; start it again on the new setup.
    private func observeConfigurationChanges() {
        guard configurationObserver == nil else { return }
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: audioEngine, queue: .main
        ) { [weak self] _ in
            guard let self, self.isRunning else { return }
            self.stop()
            self.start()
        }
    }

    private func process(_ buffer: AVAudioPCMBuffer, sessionID captureSessionID: UInt64) {
        let (threshold, handler, currentSession) = lock.withLock { (speechThreshold, bufferHandler, sessionID) }
        guard currentSession == captureSessionID else { return }
        handler?(buffer)

        guard let channelData = buffer.floatChannelData else { return }
        let frameLength = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)
        var sum: Float = 0
        for ch in 0..<channelCount {
            let samples = channelData[ch]
            for i in 0..<frameLength {
                sum += abs(samples[i])
            }
        }
        let count = frameLength * channelCount
        let average = count > 0 ? sum / Float(count) : 0

        let now = Date()
        let changed: (Bool, Bool) = lock.withLock {
            guard self.sessionID == captureSessionID else { return (false, false) }
            if average > threshold { lastSpeechTime = now }
            let speaking = now.timeIntervalSince(lastSpeechTime) < silenceDurationToStop
            guard speaking != lastReportedSpeaking else { return (false, speaking) }
            lastReportedSpeaking = speaking
            return (true, speaking)
        }
        // Publish only when it flips, and reject events from stopped capture sessions.
        if changed.0 {
            let speaking = changed.1
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isRunning,
                      self.lock.withLock({ self.sessionID == captureSessionID }) else { return }
                self.isSpeaking = speaking
            }
        }
    }

    /// Input devices for the microphone picker (UID + name). Empty preferredMicrophoneUID = system default.
    static func inputDevicesForPicker() -> [AudioDeviceList.Item] {
        AudioDeviceList.inputDevices()
    }
}
