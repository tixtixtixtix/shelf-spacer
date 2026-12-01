//
//  ShelfSpacerSettingsView.swift
//  ShelfSpacer
//

import DroppyKit
import SwiftUI

/// Native Droppy Settings pane for Shelf Spacer.
struct ShelfSpacerSettingsView: View {
    @ObservedObject var droplet: ShelfSpacerDroplet

    private var presetOptions: [ShelfSpacerPresetSelection] {
        var options = ShelfSpacerHeightPreset.allCases.map { ShelfSpacerPresetSelection.preset($0) }
        if droplet.activePreset == nil {
            options.append(.custom)
        }
        return options
    }

    var body: some View {
        DropletSettingsPane {
            DropletSettingsSection {
                VStack(alignment: .leading, spacing: 2) {
                    settingsSectionHeader("Height")
                    Text("Controls how tall the expanded notch opens when Shelf Spacer sits next to Now Playing or another widget.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            } content: {
                DropletSettingsCard {
                    settingsUnifiedPickerRow(
                        title: "Height preset",
                        subtitle: "Match solo or paired Now Playing, or choose a taller layout.",
                        options: presetOptions,
                        accessibilityLabel: "Height preset",
                        groupPosition: .top,
                        isSelected: { $0 == droplet.activePresetSelection },
                        action: { option in
                            if case .preset(let preset) = option {
                                droplet.applyPreset(preset)
                            }
                        },
                        content: { option, isSelected, isEnabled in
                            settingsUnifiedSegmentLabel(
                                icon: option.systemImage,
                                title: option.title,
                                isSelected: isSelected,
                                isEnabled: isEnabled
                            )
                        }
                    )

                    DropletStackedRow(
                        title: "Quick presets",
                        infoTip: "One-click notch heights in points. Updates the shelf automatically."
                    ) {
                        HStack(spacing: DroppySpacing.sm) {
                            ForEach(ShelfSpacerHeightPreset.allCases) { preset in
                                presetButton(for: preset)
                            }
                        }
                    }

                    DropletSliderRow(
                        title: "Notch height",
                        value: "\(Int(droplet.targetNotchHeight)) pt",
                        binding: droplet.targetNotchHeightBinding,
                        range: Double(ShelfSpacerLayoutMath.notchHeightRange.lowerBound)...Double(ShelfSpacerLayoutMath.notchHeightRange.upperBound),
                        step: 1
                    )

                    DropletControlRow(
                        title: "Card content height",
                        infoTip: "The inner card height sent to Droppy after subtracting notch and shelf chrome."
                    ) {
                        DropletValuePill(text: "\(Int(droplet.resolvedSplitContentHeight)) pt")
                    }
                }
            }

            DropletSettingsSection {
                VStack(alignment: .leading, spacing: 2) {
                    settingsSectionHeader("Width")
                    Text("Keep the spacer near zero to avoid taking space beside Now Playing, or widen it for horizontal spacing.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            } content: {
                DropletSettingsCard {
                    DropletSliderRow(
                        title: "Row width",
                        value: droplet.splitWidth == 0 ? "0 pt (min)" : "\(Int(droplet.splitWidth)) pt",
                        binding: droplet.splitWidthBinding,
                        range: Double(ShelfSpacerLayoutMath.splitWidthRange.lowerBound)...Double(ShelfSpacerLayoutMath.splitWidthRange.upperBound),
                        step: 1
                    )

                    DropletStackedRow(
                        title: "Quick widths",
                        infoTip: "You can also resize or remove Shelf Spacer directly from Droppy's Home widget editor."
                    ) {
                        HStack(spacing: DroppySpacing.sm) {
                            ForEach(ShelfSpacerWidthPreset.allCases) { preset in
                                widthPresetButton(for: preset)
                            }
                        }
                    }
                }
            }

            DropletSettingsSection {
                settingsSectionHeader("Appearance")
            } content: {
                DropletSettingsCard {
                    DropletToggleRow(
                        title: "Show guide on shelf",
                        subtitle: "Draws a faint hairline where the spacer sits so it is easier to spot while tuning.",
                        isOn: droplet.showsVisualGuideBinding
                    )

                    DropletControlRow(title: "Defaults") {
                        Button("Reset to defaults") {
                            droplet.resetToDefaults()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func presetButton(for preset: ShelfSpacerHeightPreset) -> some View {
        let isSelected = droplet.activePreset == preset
        if isSelected {
            Button(preset.shortLabel) {
                droplet.applyPreset(preset)
            }
            .buttonStyle(.borderedProminent)
            .help(preset.title)
        } else {
            Button(preset.shortLabel) {
                droplet.applyPreset(preset)
            }
            .buttonStyle(.bordered)
            .help(preset.title)
        }
    }

    @ViewBuilder
    private func widthPresetButton(for preset: ShelfSpacerWidthPreset) -> some View {
        let isSelected = abs(droplet.resolvedSplitWidth - preset.width) < 0.5
        if isSelected {
            Button(preset.label) {
                droplet.applyWidthPreset(preset)
            }
            .buttonStyle(.borderedProminent)
        } else {
            Button(preset.label) {
                droplet.applyWidthPreset(preset)
            }
            .buttonStyle(.bordered)
        }
    }
}
