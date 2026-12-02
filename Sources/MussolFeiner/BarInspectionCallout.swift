import SwiftUI

/// A read-only detail card placed in the same coordinate space as its mark.
struct BarInspectionCallout<Content: View>: View {
    let anchor: CGRect
    let size: CGSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        CalloutLayout(anchor: anchor, size: size) {
            content()
                .foregroundStyle(MussolTheme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(MussolTheme.paperLight)
                        .shadow(color: .black.opacity(0.23), radius: 5, y: 2)
                }
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(MussolTheme.rule, lineWidth: 0.5))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct CalloutLayout: Layout {
    let anchor: CGRect
    let size: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { size }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first else { return }
        let inset: CGFloat = 5
        let width = min(card.sizeThatFits(.unspecified).width, 300, max(0, bounds.width - 2 * inset))
        let cardProposal = ProposedViewSize(width: width, height: nil)
        let height = card.sizeThatFits(cardProposal).height
        let x = max(inset, min(anchor.midX - width / 2, bounds.width - inset - width))
        let roomAbove = anchor.minY - inset
        let roomBelow = bounds.height - inset - anchor.maxY
        let above = roomAbove >= height + inset || roomAbove > roomBelow
        let preferredY = above ? anchor.minY - inset - height : anchor.maxY + inset
        let y = max(inset, min(preferredY, bounds.height - inset - height))
        card.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y),
                   anchor: .topLeading, proposal: cardProposal)
    }
}

func inspectionDuration(_ duration: TimeInterval) -> String {
    guard duration.isFinite, duration > 0 else { return "0s" }
    let seconds = Int(duration) % 60
    if duration < 1 { return "<1s" }
    if duration < 60 { return "\(seconds)s" }
    return seconds == 0 ? formatHours(duration) : "\(formatHours(duration)) \(seconds)s"
}
