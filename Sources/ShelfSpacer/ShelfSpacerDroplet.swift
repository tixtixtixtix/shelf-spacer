//
//  ShelfSpacerDroplet.swift
//  ShelfSpacer
//

import Combine
import DroppyKit
import SwiftUI

/// The class Droppy's loader instantiates, named in the bundle's `NSPrincipalClass`.
@objc(ShelfSpacerPrincipal)
public final class ShelfSpacerPrincipal: NSObject, DropletPrincipal {
    public override init() { super.init() }

    @MainActor public func makeDroplet() -> AnyObject { ShelfSpacerDroplet() }
}

/// A near-zero width spacer droplet that lets you control Home shelf height and width live.
@MainActor
public final class ShelfSpacerDroplet: NSObject, ObservableObject, Droplet {
    public nonisolated static let id: DropletID = "shelf-spacer"
    public static let widgetID: ShelfWidgetID = "spacer"

    private var host: DropletHost?
    private var environmentCancellable: AnyCancellable?
    private var preferencesCancellable: AnyCancellable?
    private let layoutInvalidationSubject = PassthroughSubject<ShelfWidgetID, Never>()

    @Published public private(set) var targetNotchHeight: CGFloat = ShelfSpacerLayoutMath.defaultNotchHeight
    @Published public private(set) var splitWidth: CGFloat = ShelfSpacerLayoutMath.defaultSplitWidth
    @Published public private(set) var showsVisualGuide: Bool = false
    @Published public private(set) var notchGeometry: DropletNotchGeometry = ShelfSpacerDroplet.fallbackGeometry

    private static var fallbackGeometry: DropletNotchGeometry {
        DropletNotchGeometry(
            closedWidth: 200,
            closedHeight: DroppyShellMetrics.physicalNotchHeight,
            cornerRadius: DroppyShellMetrics.expandedShelfCornerRadius,
            isHardwareNotch: true,
            displayID: 0
        )
    }

    public func activate(host: DropletHost) throws {
        self.host = host
        notchGeometry = host.environment.notchGeometry
        loadPreferences(from: host)

        environmentCancellable = host.environment.didChange.sink { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, let host = self.host else { return }
                let updated = host.environment.notchGeometry
                guard updated != self.notchGeometry else { return }
                self.notchGeometry = updated
                self.notifyLayoutChanged()
            }
        }

        preferencesCancellable = host.preferences.didChange.sink { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let host = self.host else { return }
                self.loadPreferences(from: host)
            }
        }

        host.log.info(
            "Shelf Spacer activated (target height: \(Int(targetNotchHeight))pt, width: \(Int(splitWidth))pt)"
        )
    }

    public func deactivate() {
        environmentCancellable?.cancel()
        environmentCancellable = nil
        preferencesCancellable?.cancel()
        preferencesCancellable = nil
        host = nil
    }

    // MARK: - Computed layout values

    public var resolvedSplitContentHeight: CGFloat {
        ShelfSpacerLayoutMath.splitContentHeight(
            forTargetNotchHeight: targetNotchHeight,
            geometry: notchGeometry
        )
    }

    public var resolvedSoloContentHeight: CGFloat {
        max(ShelfSpacerLayoutMath.minimumSoloContentHeight, resolvedSplitContentHeight)
    }

    public var resolvedSplitWidth: CGFloat {
        ShelfSpacerLayoutMath.resolvedSplitWidth(for: splitWidth)
    }

    public var resolvedPairWeight: Double {
        ShelfSpacerLayoutMath.pairWeight(for: splitWidth)
    }

    public var activePreset: ShelfSpacerHeightPreset? {
        ShelfSpacerHeightPreset.matching(notchHeight: targetNotchHeight)
    }

    var activePresetSelection: ShelfSpacerPresetSelection {
        if let preset = activePreset {
            return .preset(preset)
        }
        return .custom
    }

    public var currentTraits: ShelfWidgetLayoutTraits {
        ShelfWidgetLayoutTraits(
            single: ShelfWidgetModeSize(
                width: ShelfSpacerLayoutMath.defaultSoloWidth,
                contentHeight: resolvedSoloContentHeight
            ),
            split: ShelfWidgetModeSize(
                width: resolvedSplitWidth,
                contentHeight: resolvedSplitContentHeight
            ),
            splitMinimumWidth: resolvedSplitWidth,
            pairWeight: resolvedPairWeight,
            header: .standard
        )
    }

    // MARK: - Mutations

    public func setTargetNotchHeight(_ newValue: CGFloat) {
        let range = ShelfSpacerLayoutMath.notchHeightRange
        let clamped = min(max(newValue.rounded(), range.lowerBound), range.upperBound)
        guard abs(clamped - targetNotchHeight) >= 0.5 else { return }
        targetNotchHeight = clamped
        host?.preferences.setValue(Double(clamped), forKey: ShelfSpacerPreferenceKey.targetNotchHeight)
        notifyLayoutChanged()
    }

    public func applyPreset(_ preset: ShelfSpacerHeightPreset) {
        setTargetNotchHeight(preset.notchHeight)
    }

    public func setSplitWidth(_ newValue: CGFloat) {
        let range = ShelfSpacerLayoutMath.splitWidthRange
        let clamped = min(max(newValue.rounded(), range.lowerBound), range.upperBound)
        guard abs(clamped - splitWidth) >= 0.5 else { return }
        splitWidth = clamped
        host?.preferences.setValue(Double(clamped), forKey: ShelfSpacerPreferenceKey.splitWidth)
        notifyLayoutChanged()
    }

    public func applyWidthPreset(_ preset: ShelfSpacerWidthPreset) {
        setSplitWidth(preset.width)
    }

    public func setShowsVisualGuide(_ isOn: Bool) {
        guard showsVisualGuide != isOn else { return }
        showsVisualGuide = isOn
        host?.preferences.setValue(isOn, forKey: ShelfSpacerPreferenceKey.showsVisualGuide)
    }

    public func resetToDefaults() {
        targetNotchHeight = ShelfSpacerLayoutMath.defaultNotchHeight
        splitWidth = ShelfSpacerLayoutMath.defaultSplitWidth
        showsVisualGuide = false
        host?.preferences.setValue(Double(targetNotchHeight), forKey: ShelfSpacerPreferenceKey.targetNotchHeight)
        host?.preferences.setValue(Double(splitWidth), forKey: ShelfSpacerPreferenceKey.splitWidth)
        host?.preferences.setValue(false, forKey: ShelfSpacerPreferenceKey.showsVisualGuide)
        notifyLayoutChanged()
    }

    @discardableResult
    public func openSettings() -> Bool {
        host?.workspace.openSettings() ?? false
    }

    // MARK: - Bindings

    var targetNotchHeightBinding: Binding<Double> {
        Binding(
            get: { Double(self.targetNotchHeight) },
            set: { self.setTargetNotchHeight(CGFloat($0)) }
        )
    }

    var splitWidthBinding: Binding<Double> {
        Binding(
            get: { Double(self.splitWidth) },
            set: { self.setSplitWidth(CGFloat($0)) }
        )
    }

    var showsVisualGuideBinding: Binding<Bool> {
        Binding(
            get: { self.showsVisualGuide },
            set: { self.setShowsVisualGuide($0) }
        )
    }

    // MARK: - Helpers

    private func loadPreferences(from host: DropletHost) {
        let savedHeight = host.preferences.value(forKey: ShelfSpacerPreferenceKey.targetNotchHeight, as: Double.self)
        let savedWidth = host.preferences.value(forKey: ShelfSpacerPreferenceKey.splitWidth, as: Double.self)
        let savedGuide = host.preferences.value(forKey: ShelfSpacerPreferenceKey.showsVisualGuide, as: Bool.self)

        let heightRange = ShelfSpacerLayoutMath.notchHeightRange
        let widthRange = ShelfSpacerLayoutMath.splitWidthRange

        let nextHeight = savedHeight.map {
            min(max(CGFloat($0).rounded(), heightRange.lowerBound), heightRange.upperBound)
        } ?? ShelfSpacerLayoutMath.defaultNotchHeight

        let nextWidth = savedWidth.map {
            min(max(CGFloat($0).rounded(), widthRange.lowerBound), widthRange.upperBound)
        } ?? ShelfSpacerLayoutMath.defaultSplitWidth

        let nextGuide = savedGuide ?? false

        let layoutChanged = abs(nextHeight - targetNotchHeight) >= 0.5 || abs(nextWidth - splitWidth) >= 0.5
        targetNotchHeight = nextHeight
        splitWidth = nextWidth
        showsVisualGuide = nextGuide

        if layoutChanged {
            notifyLayoutChanged()
        }
    }

    private func notifyLayoutChanged() {
        layoutInvalidationSubject.send(Self.widgetID)
        host?.shelf.invalidateLayout(for: Self.widgetID)
    }
}

// MARK: - Shelf widget

extension ShelfSpacerDroplet: ShelfWidgetCompositionProviding, ShelfWidgetDynamicLayoutProviding {
    public var widgetDescriptors: [ShelfWidgetDescriptor] {
        [
            ShelfWidgetDescriptor(
                id: Self.widgetID,
                title: "Shelf Spacer",
                systemImage: "arrow.up.and.down",
                layoutTraits: currentTraits,
                searchKeywords: ["spacer", "spacing", "height", "width", "notch", "176", "192"]
            )
        ]
    }

    public func currentLayoutTraits(for id: ShelfWidgetID) -> ShelfWidgetLayoutTraits? {
        guard id == Self.widgetID else { return nil }
        return currentTraits
    }

    public var shelfWidgetLayoutInvalidationPublisher: AnyPublisher<ShelfWidgetID, Never> {
        layoutInvalidationSubject.eraseToAnyPublisher()
    }

    public func makeWidgetContent(_ id: ShelfWidgetID, layout: ShelfWidgetLayout) -> AnyView {
        AnyView(ShelfSpacerWidgetView(droplet: self))
    }

    public func makeWidgetSettingsPopover(_ id: ShelfWidgetID) -> AnyView? { nil }
}

// MARK: - Settings pane

extension ShelfSpacerDroplet: SettingsPaneProviding {
    public func makeSettingsPane(context: SettingsPaneContext) -> AnyView {
        AnyView(ShelfSpacerSettingsView(droplet: self))
    }

    public var settingsSearchEntries: [SettingsSearchEntry] {
        [
            SettingsSearchEntry(title: "Notch height", keywords: ["spacer", "tall", "176", "192", "preset"]),
            SettingsSearchEntry(title: "Height preset", keywords: ["now playing", "compact", "solo", "paired"]),
            SettingsSearchEntry(title: "Row width", keywords: ["spacer", "zero", "narrow", "gap", "spacing"]),
            SettingsSearchEntry(title: "Show guide on shelf", keywords: ["spacer", "invisible", "line", "guide"])
        ]
    }
}

// MARK: - Widget view

private struct ShelfSpacerWidgetView: View {
    @ObservedObject var droplet: ShelfSpacerDroplet
    @Environment(\.dropletWidgetLayout) private var layout

    private static let quickPresets: [ShelfSpacerHeightPreset] = [
        .compactPaired,
        .nowPlayingSolo,
        .tall,
        .extraTall
    ]

    var body: some View {
        DropletWidgetComposition {
            soloBody
        } split: {
            splitBody
        }
        .dropletContextMenu("Shelf Spacer") {
            contextMenuItems
        }
    }

    private var soloBody: some View {
        let currentLayout = layout
        let adaptive = currentLayout?.usesAdaptiveForegrounds ?? false
        let widthText = droplet.splitWidth <= 1 ? "Minimal" : "\(Int(droplet.splitWidth)) pt"

        return ShelfWidgetScaffold("Shelf Spacer", systemImage: "arrow.up.and.down") {
            Button("Settings", systemImage: "gearshape") {
                _ = droplet.openSettings()
            }
            .labelStyle(.iconOnly)
            .help("Open Shelf Spacer settings")
        } content: {
            VStack(alignment: .leading, spacing: currentLayout?.metrics.rowSpacing ?? DroppySpacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: DroppySpacing.sm) {
                    ShelfWidgetReadout("\(Int(droplet.targetNotchHeight)) pt")
                    Spacer(minLength: DroppySpacing.sm)
                    Text(droplet.activePreset?.subtitle ?? "Custom height")
                        .droppyWidgetText(.secondary)
                        .lineLimit(1)
                }

                ShelfWidgetValueRow("Row width", value: widthText)

                Spacer(minLength: 0)

                HStack(spacing: DroppyWashChoiceButtonStyle.spacing) {
                    ForEach(Self.quickPresets) { preset in
                        Button(preset.shortLabel) {
                            droplet.applyPreset(preset)
                        }
                        .buttonStyle(
                            DroppyWashChoiceButtonStyle(
                                isSelected: droplet.activePreset == preset,
                                accent: .blue,
                                usesAdaptiveForegrounds: adaptive
                            )
                        )
                        .help(preset.title)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var splitBody: some View {
        let isPreview = layout?.isPreview ?? false
        let showsGuide = droplet.showsVisualGuide || isPreview

        return ZStack {
            Color.clear
            if showsGuide {
                Capsule(style: .continuous)
                    .fill((layout?.tertiaryForeground ?? AdaptiveColors.notchSurfaceTertiaryText).opacity(isPreview ? 0.55 : 0.35))
                    .frame(width: 2)
                    .padding(.vertical, DroppySpacing.xs)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .accessibilityLabel("Shelf Spacer, \(Int(droplet.targetNotchHeight)) points tall")
    }

    private var contextMenuItems: [DropletLiquidMenuItem] {
        var items: [DropletLiquidMenuItem] = ShelfSpacerHeightPreset.allCases.map { preset in
            DropletLiquidMenuItem(
                id: "preset-\(preset.rawValue)",
                title: preset.title,
                systemImage: preset.systemImage,
                isSelected: droplet.activePreset == preset
            ) {
                droplet.applyPreset(preset)
            }
        }

        items.append(
            DropletLiquidMenuItem(
                id: "toggle-guide",
                title: droplet.showsVisualGuide ? "Hide guide line" : "Show guide line",
                systemImage: droplet.showsVisualGuide ? "eye.slash" : "eye",
                beginsGroup: true
            ) {
                droplet.setShowsVisualGuide(!droplet.showsVisualGuide)
            }
        )

        items.append(
            DropletLiquidMenuItem(
                id: "open-settings",
                title: "Settings…",
                systemImage: "gearshape.fill"
            ) {
                _ = droplet.openSettings()
            }
        )

        return items
    }
}
