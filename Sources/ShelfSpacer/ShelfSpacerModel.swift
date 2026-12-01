//
//  ShelfSpacerModel.swift
//  ShelfSpacer
//

import CoreGraphics
import DroppyKit
import Foundation

/// Built-in height presets matching Droppy's Home shelf silhouettes.
public enum ShelfSpacerHeightPreset: String, CaseIterable, Identifiable, Sendable {
    case slim
    case compactPaired
    case nowPlayingSolo
    case tall
    case extraTall
    case spacious

    public var id: String { rawValue }

    /// Target expanded notch height in points.
    public var notchHeight: CGFloat {
        switch self {
        case .slim: return 160
        case .compactPaired: return 176
        case .nowPlayingSolo: return 192
        case .tall: return 208
        case .extraTall: return 224
        case .spacious: return 256
        }
    }

    /// Sentence-case title shown in Droppy Settings.
    public var title: String {
        switch self {
        case .slim: return "Slim (160 pt)"
        case .compactPaired: return "Paired Now Playing (176 pt)"
        case .nowPlayingSolo: return "Solo Now Playing (192 pt)"
        case .tall: return "Tall (208 pt)"
        case .extraTall: return "Extra tall (224 pt)"
        case .spacious: return "Spacious (256 pt)"
        }
    }

    /// Compact label for buttons and shelf preset pills.
    public var shortLabel: String {
        "\(Int(notchHeight))"
    }

    /// Subtitle explaining what the preset matches.
    public var subtitle: String {
        switch self {
        case .slim: return "Minimal shelf height"
        case .compactPaired: return "Matches paired Now Playing"
        case .nowPlayingSolo: return "Matches solo Now Playing"
        case .tall: return "16 pt taller than solo"
        case .extraTall: return "32 pt taller than solo"
        case .spacious: return "Generous open canvas"
        }
    }

    /// SF Symbol shown in Droppy's Liquid menu picker.
    public var systemImage: String {
        switch self {
        case .slim: return "rectangle.compress.vertical"
        case .compactPaired: return "rectangle.split.2x1"
        case .nowPlayingSolo: return "music.note"
        case .tall: return "arrow.up.and.down"
        case .extraTall: return "rectangle.expand.vertical"
        case .spacious: return "macwindow"
        }
    }

    /// Matches a height value within half a point, or returns `nil` for custom heights.
    public static func matching(notchHeight value: CGFloat) -> ShelfSpacerHeightPreset? {
        allCases.first { abs($0.notchHeight - value) < 0.5 }
    }
}

/// Picker option representing either a built-in height preset or a custom slider value.
enum ShelfSpacerPresetSelection: Hashable {
    case preset(ShelfSpacerHeightPreset)
    case custom

    var title: String {
        switch self {
        case .preset(let preset): return preset.title
        case .custom: return "Custom"
        }
    }

    var systemImage: String {
        switch self {
        case .preset(let preset): return preset.systemImage
        case .custom: return "slider.horizontal.3"
        }
    }
}

/// Built-in width presets for quickly switching between near-zero and visible horizontal spacing.
public enum ShelfSpacerWidthPreset: String, CaseIterable, Identifiable, Sendable {
    case minimal
    case hairline
    case narrow
    case medium
    case wide

    public var id: String { rawValue }

    public var width: CGFloat {
        switch self {
        case .minimal: return 1
        case .hairline: return 8
        case .narrow: return 24
        case .medium: return 48
        case .wide: return 120
        }
    }

    public var label: String {
        switch self {
        case .minimal: return "Minimal"
        case .hairline: return "8 pt"
        case .narrow: return "24 pt"
        case .medium: return "48 pt"
        case .wide: return "120 pt"
        }
    }
}

/// Converts between target total notch height and DroppyKit's card content height.
enum ShelfSpacerLayoutMath {
    static let defaultNotchHeight: CGFloat = ShelfSpacerHeightPreset.nowPlayingSolo.notchHeight
    static let defaultSplitWidth: CGFloat = 1
    static let defaultSoloWidth: CGFloat = 360

    static let notchHeightRange: ClosedRange<CGFloat> = 104...520
    static let splitWidthRange: ClosedRange<CGFloat> = 0...240

    /// Minimum content height for the solo widget so its header, readout, and presets fit cleanly.
    static let minimumSoloContentHeight: CGFloat = 104

    /// Vertical shell chrome (top clearance + bottom margin + slot insets) Droppy draws
    /// around a grouped shelf row on the current display geometry.
    static func groupedVerticalShellChrome(for geometry: DropletNotchGeometry) -> CGFloat {
        let slotInsets = DroppyShellMetrics.shelfWidgetSlotInset * 2
        let bottomInset = DroppyShellMetrics.shelfContentInsets(usesNotchStyle: false).bottom
        switch geometry.cutout {
        case .notch:
            let cutoutHeight = geometry.closedHeight > 0
                ? geometry.closedHeight
                : DroppyShellMetrics.physicalNotchHeight
            return cutoutHeight + DropletCutoutWrap.clearanceUnderCutout + bottomInset + slotInsets
        case .cameraIsland:
            let pillHeight = geometry.closedHeight > 0
                ? geometry.closedHeight
                : DroppyShellMetrics.cameraIslandHeight
            let top = DroppyShellMetrics.expandedHUDContentInsets(cameraIslandHeight: pillHeight).top
                + DropletCutoutWrap.clearanceUnderCutout
            return top + bottomInset + slotInsets
        case .none:
            let insets = DroppyShellMetrics.shelfContentInsets(usesNotchStyle: false)
            return insets.top + insets.bottom + slotInsets
        @unknown default:
            let cutoutHeight = geometry.closedHeight > 0
                ? geometry.closedHeight
                : DroppyShellMetrics.physicalNotchHeight
            return cutoutHeight + DropletCutoutWrap.clearanceUnderCutout + bottomInset + slotInsets
        }
    }

    /// Maps a user-chosen target notch height to the grouped card's content height,
    /// clamped to DroppyKit's valid `DroppyWidgetMetrics.contentHeightRange`.
    static func splitContentHeight(
        forTargetNotchHeight targetHeight: CGFloat,
        geometry: DropletNotchGeometry
    ) -> CGFloat {
        let chrome = groupedVerticalShellChrome(for: geometry)
        let rawContent = (targetHeight - chrome).rounded()
        let range = DroppyWidgetMetrics.contentHeightRange
        return min(max(rawContent, range.lowerBound), range.upperBound)
    }

    /// Effective notch height produced after DroppyKit height clamping.
    static func effectiveNotchHeight(
        forTargetNotchHeight targetHeight: CGFloat,
        geometry: DropletNotchGeometry
    ) -> CGFloat {
        let content = splitContentHeight(forTargetNotchHeight: targetHeight, geometry: geometry)
        return (content + groupedVerticalShellChrome(for: geometry)).rounded()
    }

    /// Normalized split width sent to Droppy's row layout engine.
    /// Keeps a tiny non-zero floor (1 pt) when the user picks 0 pt so Droppy always accepts
    /// the descriptor and keeps the widget selectable, removable, and resizable in the editor.
    static func resolvedSplitWidth(for configuredWidth: CGFloat) -> CGFloat {
        let clamped = min(max(configuredWidth.isFinite ? configuredWidth : defaultSplitWidth, splitWidthRange.lowerBound), splitWidthRange.upperBound)
        return max(1, clamped)
    }

    /// Relative row weight proportional to width so a near-zero spacer does not steal width
    /// from Now Playing or neighboring widgets.
    static func pairWeight(for configuredWidth: CGFloat) -> Double {
        let width = resolvedSplitWidth(for: configuredWidth)
        return max(0.001, Double(width) / 210.0)
    }
}

/// Droplet preference keys stored in `host.preferences`.
enum ShelfSpacerPreferenceKey {
    static let targetNotchHeight = "targetNotchHeight"
    static let splitWidth = "splitWidth"
    static let showsVisualGuide = "showsVisualGuide"
}
