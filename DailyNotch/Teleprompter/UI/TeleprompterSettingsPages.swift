import AppKit
import Speech
import SwiftUI

// MARK: - Teleprompter Settings Page

struct TeleprompterSettingsPage: View {
    @AppStorage(NotchyKeys.fontSize) private var fontSize: Double = 16
    @AppStorage(NotchyKeys.textColor) private var textColorHex = "FFFFFF"
    @AppStorage(NotchyKeys.textOpacity) private var textOpacity: Double = 1
    @AppStorage(NotchyKeys.textAlignment) private var textAlignment: Int = 0
    @AppStorage(NotchyKeys.mirrorMode) private var mirrorMode: Int = 0
    @AppStorage(NotchyKeys.contentPadding) private var contentPadding: Double = 14
    @AppStorage(NotchyKeys.scrollSpeed) private var scrollSpeed: Double = 40
    @AppStorage(NotchyKeys.pauseOnHover) private var pauseOnHover = true
    @AppStorage(NotchyKeys.autoScrollPlaying) private var autoScrollPlaying = false
    @AppStorage(NotchyKeys.windowWidth) private var windowWidth: Double = 0
    @AppStorage(NotchyKeys.windowHeight) private var windowHeight: Double = 320
    @AppStorage(NotchyKeys.windowOpacity) private var windowOpacity: Double = 1
    @AppStorage(NotchyKeys.showInScreenCapture) private var showInScreenCapture = false
    @AppStorage(NotchyKeys.scriptEditorTheme) private var scriptEditorTheme: Int = 0
    @AppStorage(NotchyKeys.scriptEditorFontSize) private var scriptEditorFontSize: Double = 14

    var body: some View {
        SettingsPage {
            SettingsSectionTitle(title: "Teleprompter", subtitle: "settings_text_subtitle")
            PrompterPreview(
                fontSize: fontSize, color: colorFromHex(textColorHex), opacity: textOpacity,
                alignment: textAlignment, mirror: mirrorMode, padding: contentPadding)

            SettingsGroup {
                SettingsRow(
                    symbol: "text.aligncenter", color: SettingsPageID.teleprompter.color,
                    title: "Teleprompter", subtitle: "Open the teleprompter in the notch or edit your scripts"
                ) {
                    HStack(spacing: 8) {
                        Button("Scripts…") { AppDelegate.shared?.showScriptsWindow() }
                            .fixedSize()
                        Button("Open Teleprompter") { AppDelegate.shared?.openTeleprompter() }
                            .buttonStyle(.borderedProminent)
                            .fixedSize()
                    }
                }
            }

            SettingsGroup(title: "settings_page_text") {
                SettingsSliderRow(
                    symbol: "textformat.size", color: SettingsPageID.teleprompter.color, title: "label_font_size",
                    value: $fontSize, range: 10...48, step: 1, format: { "\(Int($0)) pt" })
                SettingsColorRow(
                    symbol: "paintpalette.fill", color: Color(hex: "#EC4899"), title: "picker_text_color",
                    selection: Binding(get: { colorFromHex(textColorHex) }, set: { textColorHex = hexFromColor($0) }))
                SettingsSliderRow(
                    symbol: "circle.lefthalf.filled", color: Color(hex: "#64748B"), title: "label_text_opacity",
                    subtitle: "text_opacity_help",
                    value: $textOpacity, range: 0.1...1, step: 0.05, format: { "\(Int(($0 * 100).rounded()))%" })
                SettingsPickerRow(
                    symbol: "text.alignleft", color: Color(hex: "#0EA5E9"), title: "alignment_menu",
                    selection: $textAlignment
                ) {
                    Text(String(localized: "align_left")).tag(0)
                    Text(String(localized: "align_center")).tag(1)
                    Text(String(localized: "align_right")).tag(2)
                    Text(String(localized: "align_justified")).tag(3)
                }
                SettingsPickerRow(
                    symbol: "arrow.left.and.right.righttriangle.left.righttriangle.right.fill", color: Color(hex: "#8B5CF6"),
                    title: "mirror_menu", subtitle: "mirror_setting_help",
                    selection: $mirrorMode
                ) {
                    Text(String(localized: "mirror_normal")).tag(0)
                    Text(String(localized: "mirror_h")).tag(1)
                    Text(String(localized: "mirror_v")).tag(2)
                    Text(String(localized: "mirror_hv")).tag(3)
                }
                SettingsSliderRow(
                    symbol: "rectangle.inset.filled", color: Color(hex: "#F59E0B"), title: "label_content_padding",
                    subtitle: "content_padding_help",
                    value: $contentPadding, range: 0...40, step: 2, format: { "\(Int($0)) pt" })
            }

            SettingsGroup(title: "settings_page_scrolling", footer: "scroll_speed_footer") {
                SettingsSliderRow(
                    symbol: "speedometer", color: Color(hex: "#0EA5E9"), title: "label_scroll_speed",
                    subtitle: "scroll_speed_help",
                    value: $scrollSpeed, range: 10...120, step: 5,
                    format: { String(format: String(localized: "points_per_second"), Int($0)) })
                SettingsToggleRow(
                    symbol: "play.fill", color: Color(hex: "#22C55E"), title: "scroll_auto_short",
                    subtitle: "auto_scroll_help", isOn: $autoScrollPlaying)
                SettingsToggleRow(
                    symbol: "cursorarrow.rays", color: Color(hex: "#F59E0B"), title: "toggle_pause_on_hover",
                    subtitle: "pause_on_hover_help", isOn: $pauseOnHover)
            }

            SettingsGroup(title: "Window") {
                SettingsSliderRow(
                    symbol: "arrow.left.and.right", color: Color(hex: "#6366F1"), title: "label_width",
                    value: $windowWidth, range: 0...900, step: 20,
                    format: { $0 == 0 ? String(localized: "Automatic") : "\(Int($0)) pt" })
                SettingsSliderRow(
                    symbol: "arrow.up.and.down", color: Color(hex: "#6366F1"), title: "label_height",
                    value: $windowHeight, range: 200...600, step: 20,
                    format: { "\(Int($0)) pt" })
                SettingsSliderRow(
                    symbol: "circle.lefthalf.filled", color: Color(hex: "#64748B"), title: "label_window_opacity",
                    value: $windowOpacity, range: 0.2...1, step: 0.05,
                    format: { "\(Int(($0 * 100).rounded()))%" })
                SettingsToggleRow(
                    symbol: "video.slash.fill", color: Color(hex: "#EF4444"),
                    title: "toggle_show_in_capture", subtitle: "show_in_capture_help",
                    isOn: $showInScreenCapture)
            }
            .onChange(of: windowWidth) { _, _ in NotchyState.shared.windowController.refreshWindowFrame() }
            .onChange(of: windowHeight) { _, _ in NotchyState.shared.windowController.refreshWindowFrame() }
            .onChange(of: showInScreenCapture) { _, _ in NotchyState.shared.windowController.applySharingType() }

            SettingsGroup(title: "settings_page_editor") {
                SettingsPickerRow(
                    symbol: "circle.lefthalf.striped.horizontal", color: Color(hex: "#6B7280"),
                    title: "label_editor_theme", selection: $scriptEditorTheme
                ) {
                    Text(String(localized: "editor_theme_system")).tag(0)
                    Text(String(localized: "editor_theme_light")).tag(1)
                    Text(String(localized: "editor_theme_dark")).tag(2)
                }
                SettingsSliderRow(
                    symbol: "textformat.size", color: Color(hex: "#64748B"),
                    title: "label_editor_font_size",
                    value: $scriptEditorFontSize, range: 11...28, step: 1,
                    format: { "\(Int($0)) pt" })
            }
        }
    }
}

/// A few lines of script drawn the way the prompter shows them.
private struct PrompterPreview: View {
    let fontSize: Double
    let color: Color
    let opacity: Double
    let alignment: Int
    let mirror: Int
    let padding: Double

    private var textAlignment: TextAlignment {
        switch alignment {
        case 1: return .center
        case 2: return .trailing
        default: return .leading
        }
    }

    private var frameAlignment: Alignment {
        switch alignment {
        case 1: return .top
        case 2: return .topTrailing
        default: return .topLeading
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettingsPalette.previewBackdrop)
            VStack(spacing: 0) {
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
                    .fill(Color.black)
                    .frame(width: 120, height: 18)
                Text(String(localized: "settings_preview_script"))
                    .font(.system(size: min(fontSize, 30)))
                    .foregroundStyle(color.opacity(opacity))
                    .multilineTextAlignment(textAlignment)
                    .frame(maxWidth: .infinity, alignment: frameAlignment)
                    .padding(max(6, padding * 0.6))
                    .scaleEffect(x: mirror == 1 || mirror == 3 ? -1 : 1, y: mirror == 2 || mirror == 3 ? -1 : 1)
            }
            .frame(maxWidth: 440)
            .background(
                UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14)
                    .fill(Color.black.opacity(0.92)))
            .clipped()
        }
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - Voice Settings Page

struct TeleprompterVoiceSettingsPage: View {
    @AppStorage(NotchyKeys.voiceControlEnabled) private var voiceControlEnabled = true
    @AppStorage(NotchyKeys.voiceMode) private var voiceModeRaw = VoiceMode.level.rawValue
    @AppStorage(NotchyKeys.micSensitivity) private var micSensitivity: Double = 50
    @AppStorage(NotchyKeys.preferredMicrophoneUID) private var preferredMicrophoneUID = ""
    @AppStorage(NotchyKeys.speechLocale) private var speechLocale = ""
    @AppStorage(NotchyKeys.highlightSpokenText) private var highlightSpokenText = true
    @ObservedObject private var follower = NotchyState.shared.speechFollower
    @ObservedObject private var audio = NotchyState.shared.audioMonitor
    @ObservedObject private var store = ScriptStore.shared
    @State private var microphones: [AudioDeviceList.Item] = []
    @State private var languages: [Locale] = []
    @State private var detectedLanguage: String?

    private var mode: VoiceMode { VoiceMode(rawValue: voiceModeRaw) ?? .level }

    var body: some View {
        SettingsPage {
            SettingsSectionTitle(title: "settings_page_voice", subtitle: "settings_voice_subtitle")
            SettingsGroup {
                SettingsToggleRow(
                    symbol: "mic.fill", color: SettingsPageID.voice.color, title: "toggle_listen",
                    subtitle: "voice_control_help", isOn: $voiceControlEnabled)
            }
            if audio.isDenied {
                SettingsGroup {
                    SettingsRow(symbol: "mic.slash.fill", color: Color(hex: "#6B7280"), title: "mic_denied_title",
                                subtitle: "mic_denied_help") {
                        Button(String(localized: "button_open_system_settings")) {
                            openPrivacy("Privacy_Microphone")
                        }
                    }
                }
            }
            HStack(spacing: 14) {
                VisualChoiceCard(title: "voice_mode_level", isSelected: mode == .level) {
                    voiceModeRaw = VoiceMode.level.rawValue
                } preview: {
                    VoiceModePreview(mode: .level)
                }
                VisualChoiceCard(title: "voice_mode_follow", isSelected: mode == .follow) {
                    voiceModeRaw = VoiceMode.follow.rawValue
                } preview: {
                    VoiceModePreview(mode: .follow)
                }
            }
            .disabled(!voiceControlEnabled)
            Text(String(localized: mode == .level ? "voice_mode_level_help" : "voice_mode_follow_help"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            if mode == .follow {
                followStatus
                SettingsGroup(footer: "speech_language_footer") {
                    SettingsPickerRow(
                        symbol: "globe", color: Color(hex: "#3B82F6"), title: "picker_speech_language",
                        subtitle: autoLanguageSubtitle,
                        selection: $speechLocale
                    ) {
                        Text(String(localized: "speech_language_auto")).tag("")
                        Divider()
                        ForEach(languages, id: \.identifier) { locale in
                            Text(Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier)
                                .tag(locale.identifier)
                        }
                    }
                    SettingsToggleRow(
                        symbol: "highlighter", color: Color(hex: "#EAB308"), title: "toggle_highlight_spoken",
                        subtitle: "highlight_spoken_help", isOn: $highlightSpokenText)
                }
                .disabled(!voiceControlEnabled)
            } else {
                SettingsGroup {
                    SettingsSliderRow(
                        symbol: "dial.medium.fill", color: Color(hex: "#F97316"), title: "label_sensitivity",
                        subtitle: "sensitivity_help",
                        value: $micSensitivity, range: 0...100, step: 5, format: sensitivityLabel)
                }
                .disabled(!voiceControlEnabled)
            }

            SettingsGroup(footer: "mic_picker_help_app") {
                SettingsPickerRow(
                    symbol: "mic.circle.fill", color: Color(hex: "#14B8A6"), title: "picker_microphone",
                    selection: $preferredMicrophoneUID
                ) {
                    Text(String(localized: "mic_system_default")).tag("")
                    ForEach(microphones) { device in
                        Text(device.name).tag(device.id)
                    }
                }
            }
            .disabled(!voiceControlEnabled)
        }
        .onAppear {
            microphones = AudioMonitor.inputDevicesForPicker()
        }
        .task {
            languages = await SpeechFollower.availableLocales()
        }
        .task(id: store.currentScriptBody) {
            let locale = await SpeechFollower.locale(forText: store.currentScriptBody)
            detectedLanguage = Locale.current.localizedString(forIdentifier: locale.identifier) ?? locale.identifier
        }
    }

    @ViewBuilder
    private var followStatus: some View {
        switch follower.status {
        case .denied:
            SettingsGroup {
                SettingsRow(symbol: "exclamationmark.bubble.fill", color: Color(hex: "#6B7280"),
                            title: "follow_status_denied_title", subtitle: "follow_status_denied_help") {
                    Button(String(localized: "button_open_system_settings")) {
                        openPrivacy("Privacy_SpeechRecognition")
                    }
                }
            }
        case .unsupportedLanguage(let name):
            SettingsGroup {
                SettingsRow(symbol: "character.bubble.fill", color: Color(hex: "#F59E0B"),
                            title: "follow_status_unsupported_title",
                            subtitle: String(format: String(localized: "follow_status_unsupported"), name)) {
                    EmptyView()
                }
            }
        case .downloadingLanguage(let name):
            SettingsGroup {
                SettingsRow(symbol: "arrow.down.circle.fill", color: Color(hex: "#0EA5E9"),
                            title: "follow_status_downloading_title",
                            subtitle: String(format: String(localized: "follow_status_downloading"), name)) {
                    ProgressView().controlSize(.small)
                }
            }
        default:
            EmptyView()
        }
    }

    private var autoLanguageSubtitle: String? {
        guard speechLocale.isEmpty, let detectedLanguage else { return nil }
        return String(format: String(localized: "speech_language_detected"), detectedLanguage)
    }

    private func sensitivityLabel(_ value: Double) -> String {
        if value < 25 { return String(localized: "sensitivity_low") }
        if value < 75 { return String(localized: "sensitivity_medium") }
        return String(localized: "sensitivity_high")
    }

    private func openPrivacy(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Little prompter with the two ways voice can drive it: steady bars of sound, or the word being read lit up.
private struct VoiceModePreview: View {
    let mode: VoiceMode

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if mode == .level {
                HStack(alignment: .center, spacing: 3) {
                    ForEach([6, 12, 18, 10, 16, 8, 14, 20, 9, 5], id: \.self) { h in
                        Capsule().fill(Color.white.opacity(0.8)).frame(width: 3, height: CGFloat(h))
                    }
                }
                .frame(height: 22)
                line(width: 120, opacity: 0.8)
                line(width: 96, opacity: 0.8)
            } else {
                line(width: 110, opacity: 0.3)
                HStack(spacing: 4) {
                    line(width: 30, opacity: 0.3)
                    Capsule().fill(Color.yellow.opacity(0.9)).frame(width: 30, height: 6)
                    line(width: 44, opacity: 0.85)
                }
                line(width: 118, opacity: 0.85)
                line(width: 84, opacity: 0.85)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.black.opacity(0.85)))
    }

    private func line(width: CGFloat, opacity: Double) -> some View {
        Capsule().fill(Color.white.opacity(opacity)).frame(width: width, height: 6)
    }
}
