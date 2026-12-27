import SwiftUI

public struct PlayerOptionsSheet: View {
    @ObservedObject public var viewModel: PlayerViewModel
    public let onLock: () -> Void
    @Environment(\.dismiss) private var dismiss

    public init(viewModel: PlayerViewModel, onLock: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onLock = onLock
    }

    public var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    selectionList(
                        title: L10n.playbackSpeedTitle,
                        items: PlaybackSpeed.allCases.map { ($0.menuLabel, $0 == viewModel.playbackSpeed) }
                    ) { index in
                        viewModel.setPlaybackSpeed(PlaybackSpeed.allCases[index])
                    }
                } label: {
                    optionRow(
                        icon: "gauge.with.dots.needle.33percent",
                        title: L10n.playbackSpeedTitle,
                        value: viewModel.playbackSpeed.shortLabel
                    )
                }

                NavigationLink {
                    qualityList
                } label: {
                    optionRow(
                        icon: "tv",
                        title: L10n.quality,
                        value: viewModel.selectedQualityLabel ?? L10n.qualityAuto
                    )
                }

                NavigationLink {
                    audioList
                } label: {
                    optionRow(
                        icon: "speaker.wave.2",
                        title: L10n.audioTrack,
                        value: selectedAudioName
                    )
                }

                NavigationLink {
                    selectionList(
                        title: L10n.aspectRatio,
                        items: PlayerAspectRatio.allCases.map { (aspectLabel($0), $0 == viewModel.aspectRatio) }
                    ) { index in
                        viewModel.aspectRatio = PlayerAspectRatio.allCases[index]
                    }
                } label: {
                    optionRow(
                        icon: "aspectratio",
                        title: L10n.aspectRatio,
                        value: aspectLabel(viewModel.aspectRatio)
                    )
                }

                NavigationLink {
                    JumpToTimeView(viewModel: viewModel)
                } label: {
                    optionRow(
                        icon: "clock.arrow.circlepath",
                        title: L10n.jumpToTime,
                        value: JumpToTimeParser.formatClock(viewModel.currentTime)
                    )
                }

                NavigationLink {
                    VideoInfoView(viewModel: viewModel)
                } label: {
                    optionRow(
                        icon: "info.circle",
                        title: L10n.videoInfo,
                        value: ""
                    )
                }

                Button {
                    onLock()
                    dismiss()
                } label: {
                    optionRow(
                        icon: "lock.fill",
                        title: L10n.lockPlayer,
                        value: ""
                    )
                }
            }
            .navigationTitle(L10n.playerOptions)
            .inlineNavigationBarTitleDisplayMode()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.done) {
                        dismiss()
                    }
                }
            }
        }
        .adaptiveMediumLargeSheet(macWidth: 460, macHeight: 560)
    }

    private var selectedAudioName: String {
        viewModel.audioTrackOptions.first { $0.id == viewModel.selectedAudioTrackId }?.displayName ?? "-"
    }

    private func aspectLabel(_ aspect: PlayerAspectRatio) -> String {
        switch aspect {
        case .original: return L10n.aspectOriginal
        case .stretch: return L10n.aspectStretch
        default: return aspect.rawValue
        }
    }

    private func optionRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.yellow)
                .frame(width: 24)
            Text(title)
                .foregroundColor(.primary)
            Spacer()
            if !value.isEmpty {
                Text(value)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func selectionList(
        title: String,
        items: [(label: String, isSelected: Bool)],
        onSelect: @escaping (Int) -> Void
    ) -> some View {
        List {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                Button {
                    onSelect(index)
                } label: {
                    HStack {
                        Text(item.label)
                            .foregroundColor(.primary)
                        Spacer()
                        if item.isSelected {
                            Image(systemName: "checkmark")
                                .foregroundColor(.yellow)
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
        .inlineNavigationBarTitleDisplayMode()
    }

    private var qualityList: some View {
        List {
            if viewModel.isQualitySelectionAvailable {
                Button {
                    viewModel.selectQuality(variantUri: nil)
                } label: {
                    HStack {
                        Text(L10n.qualityAuto)
                            .foregroundColor(.primary)
                        Spacer()
                        if viewModel.selectedQualityUri == nil {
                            Image(systemName: "checkmark")
                                .foregroundColor(.yellow)
                        }
                    }
                }
                ForEach(viewModel.availableQualities) { variant in
                    Button {
                        viewModel.selectQuality(variantUri: variant.uri)
                    } label: {
                        HStack {
                            Text(variant.displayLabel)
                                .foregroundColor(.primary)
                            Spacer()
                            if viewModel.selectedQualityUri.map({ HlsPlaylistParser.variantIdentity($0) }) == variant.id {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.yellow)
                            }
                        }
                    }
                }
            } else {
                Text(L10n.qualityUnavailable)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle(L10n.quality)
        .inlineNavigationBarTitleDisplayMode()
    }

    private var audioList: some View {
        List {
            if viewModel.audioTrackOptions.isEmpty {
                Text(L10n.audioUnavailable)
                    .foregroundColor(.secondary)
            } else {
                ForEach(viewModel.audioTrackOptions) { option in
                    Button {
                        viewModel.selectAudioTrack(id: option.id)
                    } label: {
                        HStack {
                            Text(option.displayName)
                                .foregroundColor(.primary)
                            Spacer()
                            if option.id == viewModel.selectedAudioTrackId {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.yellow)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(L10n.audioTrack)
        .inlineNavigationBarTitleDisplayMode()
    }
}

private struct JumpToTimeView: View {
    @ObservedObject var viewModel: PlayerViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    @State private var showsError: Bool = false

    var body: some View {
        Form {
            Section {
                Text(L10n.jumpPosition(
                    current: JumpToTimeParser.formatClock(viewModel.currentTime),
                    duration: JumpToTimeParser.formatClock(viewModel.duration)
                ))
                .foregroundColor(.secondary)

                TextField("00:00:00", text: $text)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .keyboardType(.numbersAndPunctuation)
                    #endif
                    .submitLabel(.go)
                    .onSubmit { jump() }

                if showsError {
                    Text(L10n.jumpInvalid)
                        .font(.caption)
                        .foregroundColor(.red)
                }

                Button(L10n.jumpGo) {
                    jump()
                }
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle(L10n.jumpToTime)
        .inlineNavigationBarTitleDisplayMode()
    }

    private func jump() {
        guard let target = JumpToTimeParser.parse(text),
              viewModel.duration <= 0 || target <= viewModel.duration else {
            showsError = true
            return
        }
        viewModel.seek(to: target)
        dismiss()
    }
}

private struct VideoInfoView: View {
    @ObservedObject var viewModel: PlayerViewModel
    @State private var info: VideoInfo?

    var body: some View {
        List {
            infoRow(L10n.infoResolution, info?.resolution)
            infoRow(L10n.infoCodec, info?.videoCodec)
            infoRow(L10n.infoBitrate, info?.bitrateLabel)
            infoRow(L10n.infoFrameRate, frameRateLabel)
            infoRow(L10n.infoAudio, info?.audioDescription)
            infoRow(
                L10n.infoDuration,
                (info?.durationSeconds ?? 0) > 0
                    ? JumpToTimeParser.formatClock(info?.durationSeconds ?? 0)
                    : nil
            )
        }
        .navigationTitle(L10n.videoInfo)
        .inlineNavigationBarTitleDisplayMode()
        .onAppear {
            info = viewModel.videoInfo()
        }
    }

    private var frameRateLabel: String? {
        guard let frameRate = info?.frameRate, frameRate > 0 else { return nil }
        var text = String(format: "%.3f", frameRate)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return "\(text) fps"
    }

    private func infoRow(_ title: String, _ value: String?) -> some View {
        HStack {
            Text(title)
                .foregroundColor(.primary)
            Spacer()
            Text(value ?? "-")
                .foregroundColor(.secondary)
        }
    }
}
