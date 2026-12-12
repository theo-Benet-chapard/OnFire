import SwiftUI

//============================================ FIELDSETS ============================================
//pour faire des fieldsets et legend comme en HTML

struct LegendBorderShape: Shape {
    var legendWidth: CGFloat
    var legendSpacing: CGFloat = 8
    var legendLeadingOffset: CGFloat = 12
    var cornerRadius: CGFloat = 10

    var animatableData: CGFloat {
        get { legendWidth }
        set { legendWidth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, rect.width / 2, rect.height / 2)
        let gapStart = max(r, legendLeadingOffset)
        let gapEnd = min(rect.width - r, gapStart + max(0, legendWidth + legendSpacing * 2))

        var path = Path()

        // Start just after the top-left corner along the top edge
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))

        if gapEnd > gapStart {
            // Top edge before legend gap
            path.addLine(to: CGPoint(x: rect.minX + gapStart, y: rect.minY))
            // Jump across the legend gap along the top edge
            path.move(to: CGPoint(x: rect.minX + gapEnd, y: rect.minY))
        }

        // Top edge to top-right corner
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )

        // Right edge & bottom-right corner
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addArc(
            center: CGPoint(x: rect.maxX - r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )

        // Bottom edge & bottom-left corner
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.maxY - r),
            radius: r,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        // Left edge & top-left corner
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addArc(
            center: CGPoint(x: rect.minX + r, y: rect.minY + r),
            radius: r,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )

        return path
    }
}

struct HtmlFieldset<Legend: View, Content: View>: View {
    @ViewBuilder let legend: () -> Legend
    @ViewBuilder let content: () -> Content

	//var spacing: CGFloat = 8
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 6
    var topContentGap: CGFloat = 4

    @State private var legendSize: CGSize = .zero
    private let legendLeadingOffset: CGFloat = 14
    private let legendSpacing: CGFloat = 5

    var body: some View {
        let topInset = max(legendSize.height / 2, 6)

        VStack(alignment: .leading, spacing: 0) {
            content()
                .padding(.top, topInset + topContentGap)
                .padding(.horizontal, horizontalPadding)
                .padding(.bottom, verticalPadding)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topLeading) {
            LegendBorderShape(
                legendWidth: legendSize.width,
                legendSpacing: legendSpacing,
                legendLeadingOffset: legendLeadingOffset,
                cornerRadius: 10
            )
            .stroke(Color.secondary.opacity(0.45), lineWidth: 1)
            .padding(.top, topInset)
        }
        .overlay(alignment: .topLeading) {
            legend()
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, legendSpacing)
                .padding(.leading, legendLeadingOffset)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(key: LegendSizeKey.self, value: geo.size)
                    }
                )
        }
        .onPreferenceChange(LegendSizeKey.self) { newSize in
            if newSize != legendSize {
                legendSize = newSize
            }
        }
    }
}

private struct LegendSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

//========================================================================================
