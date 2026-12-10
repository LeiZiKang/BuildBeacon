import SwiftUI

/// Descriptor for a single segment inside `EditorialSegmentedControl`.
struct EditorialSegmentItem<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var count: Int? = nil
    var dotTint: Color? = nil

    var id: Value { value }
}

/// Restrained monochrome segmented control inspired by Linear and Things 3.
/// Avoids high-saturation system-blue fills so build status colors remain the sole chromatic focal point.
struct EditorialSegmentedControl<Value: Hashable>: View {
    let items: [EditorialSegmentItem<Value>]
    @Binding var selection: Value
    var compact: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredValue: Value?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                segmentButton(for: item)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: compact ? 7 : 8, style: .continuous)
                .fill(BeaconTheme.segmentedTrack(for: colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 7 : 8, style: .continuous)
                .strokeBorder(BeaconTheme.hairline(for: colorScheme), lineWidth: 0.75)
        )
    }

    private func segmentButton(for item: EditorialSegmentItem<Value>) -> some View {
        let isSelected = selection == item.value
        let isHovered = hoveredValue == item.value

        return Button {
            withAnimation(.easeOut(duration: 0.14)) {
                selection = item.value
            }
        } label: {
            HStack(spacing: compact ? 4 : 5) {
                if let dotTint = item.dotTint, (item.count ?? 0) > 0 {
                    Circle()
                        .fill(dotTint)
                        .frame(width: 5.5, height: 5.5)
                }

                Text(item.title)
                    .font(.system(size: compact ? 11 : 11.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(isSelected ? Color.primary : (isHovered ? Color.primary.opacity(0.82) : Color.secondary))

                if let count = item.count, count > 0 {
                    Text("\(count)")
                        .font(.system(size: compact ? 10 : 10.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(isSelected ? Color.primary.opacity(0.75) : Color.secondary.opacity(0.75))
                }
            }
            .padding(.horizontal, compact ? 7.5 : 8.5)
            .padding(.vertical, compact ? 3.5 : 4.5)
            .background(
                RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
                    .fill(isSelected ? BeaconTheme.segmentedThumb(for: colorScheme) : .clear)
                    .shadow(
                        color: isSelected ? Color.black.opacity(colorScheme == .dark ? 0.32 : 0.08) : .clear,
                        radius: 2,
                        y: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
                    .strokeBorder(
                        isSelected ? BeaconTheme.segmentedThumbBorder(for: colorScheme) : .clear,
                        lineWidth: 0.5
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredValue = hovering ? item.value : (hoveredValue == item.value ? nil : hoveredValue)
        }
    }
}

/// Quiet 26×26 editorial icon button with subtle hover surface used in toolbars and popovers.
struct EditorialIconButton: View {
    let systemName: String
    var isActive: Bool = false
    var activeTint: Color? = nil
    let helpText: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(foregroundColor)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(backgroundColor)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(helpText)
    }

    private var foregroundColor: Color {
        if isActive, let activeTint {
            return activeTint
        }
        return isActive || isHovering ? .primary : .secondary
    }

    private var backgroundColor: Color {
        if isActive, let activeTint {
            return activeTint.opacity(0.14)
        }
        return isActive || isHovering ? Color.primary.opacity(0.065) : .clear
    }
}
