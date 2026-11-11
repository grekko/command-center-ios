import ActivityKit
import AppIntents
import CompanionKit
import SwiftUI
import WidgetKit

@main
struct NeedsYouCardBundle: WidgetBundle {
    var body: some Widget { NeedsYouCard() }
}

/// The Needs-you Card (spec NC-4…6, NC-9…10): how many Needs you entries are open and the top one.
/// Tapping it opens the top entry's page through the app's `cc-ios://` link.
/// The `.small` family is the paired Apple Watch's Smart Stack.
struct NeedsYouCard: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NeedsYouAttributes.self) { context in
            CardView(state: context.state)
                .widgetURL(PushTarget(path: context.state.topPath).deepLink)
                .activityBackgroundTint(nil)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "person.crop.circle.badge.exclamationmark").font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(state.count, format: .number).font(.title2.bold()).monospacedDigit()
                }
                // The title in the top row, so the bottom keeps its height for `top_why`, `top_body` and Approve.
                DynamicIslandExpandedRegion(.center) {
                    Text(state.topTitle).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Entry(state: state, title: false).controlSize(.small)
                }
            } compactLeading: {
                Image(systemName: "person.crop.circle.badge.exclamationmark")
            } compactTrailing: {
                Text(state.count, format: .number).monospacedDigit()
            } minimal: {
                Text(state.count, format: .number).monospacedDigit()
            }
            .widgetURL(PushTarget(path: state.topPath).deepLink)
            .keylineTint(Color("AccentColor"))
            .contentMargins(.bottom, 12, for: .expanded)
        }
        .supplementalActivityFamilies([.small])
    }
}

/// Picks the layout for where the Card is shown: Lock Screen (`.medium`) or Apple Watch (`.small`).
struct CardView: View {
    let state: NeedsYouState
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small: WatchView(state: state)
        default: LockScreenView(state: state)
        }
    }
}

/// The Apple Watch Smart Stack layout (NC-9): the headline and the top entry's title, no body.
/// With Approve, `top_body` (what gets approved) replaces the title, then the button.
/// `top_why` (NC-20) gets 1 line where it fits, else it is left out: never at the cost of `top_body`'s 2 lines.
struct WatchView: View {
    let state: NeedsYouState

    var body: some View {
        ViewThatFits(in: .vertical) {
            if state.topWhy != nil { content(why: true) }
            content(why: false)
        }
    }

    private func content(why: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(cardHeadline(state.count), systemImage: "person.crop.circle.badge.exclamationmark")
                .font(state.topApprove == nil ? .headline : .footnote.weight(.semibold))
                .foregroundStyle(Color("AccentColor"))
            if state.topApprove == nil {
                Text(state.topTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                WhyText(state: state, lines: why ? 1 : 0)
            } else {
                WhyText(state: state, lines: why ? 1 : 0)
                Text(state.topBody).font(.footnote).lineLimit(2)
                ApproveButton(state: state).controlSize(.small)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

/// `top_why` (NC-20): context only, never part of what Approve approves. Nothing when absent or given 0 lines.
struct WhyText: View {
    let state: NeedsYouState
    let lines: Int

    var body: some View {
        if lines > 0, let topWhy = state.topWhy {
            Text(topWhy).font(.footnote).foregroundStyle(.secondary).lineLimit(lines)
        }
    }
}

struct LockScreenView: View {
    let state: NeedsYouState

    var body: some View {
        Entry(state: state, headline: true).padding(.horizontal).padding(.vertical, 12)
    }
}

/// card.count, shared by the Lock Screen and the Apple Watch.
func cardHeadline(_ count: Int) -> String {
    String(localized: "\(count) need you", comment: "card.count: Needs-you Card headline; plural one is \"1 needs you\"")
}

/// Approve (NC-11): only when the Command Center marks the top entry approvable; also on the Apple Watch (ADR 0006).
/// Below `Entry`, so the command or prompt it approves shows first. After a tap, its outcome in its place (NC-19).
struct ApproveButton: View {
    let state: NeedsYouState

    var body: some View {
        if let status = state.approveStatus, state.topApprove != nil {
            ApproveStatusLabel(status: status)
        } else if let approval = state.topApprove {
            Button(intent: ApproveOnCardIntent(approval, text: state.topBody, path: state.topPath)) {
                Label(String(localized: "card.approve", defaultValue: "Approve", comment: "card.approve: approves the top entry, a Command Request or a waiting Session's permission prompt (Yes)"),
                      systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color("AccentColor"))
            .foregroundStyle(.black) // white on the salmon accent is ~2.6:1; black is ~8:1
            .handGestureShortcut(.primaryAction, isEnabled: false) // never the watch's double tap (ADR 0006, NC-18 b)
        }
    }
}

/// NC-19: what became of the tap, until the Command Center's next update replaces the Card's content.
struct ApproveStatusLabel: View {
    let status: NeedsYouState.ApproveStatus

    var body: some View {
        let (text, symbol, color): (String, String, Color) = switch status {
        case .approving: (String(localized: "card.approve.approving", defaultValue: "Approving…", comment: "card.approve.approving: shown in place of Approve right after the tap, until the Command Center answers"), "hourglass", .secondary)
        case .approved: (String(localized: "card.approve.approved", defaultValue: "Approved", comment: "card.approve.approved: the Command Center took the Approve (204)"), "checkmark.circle.fill", .green)
        case .alreadyDecided: (String(localized: "card.approve.already", defaultValue: "Already decided", comment: "card.approve.already: the entry was decided before the tap, e.g. in the Popover (409)"), "checkmark.circle", .secondary)
        case .failed: (String(localized: "card.approve.failed", defaultValue: "Didn't go through", comment: "card.approve.failed: the Approve failed; a notification offers to open it in the app"), "exclamationmark.triangle.fill", .orange)
        }
        Label(text, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(.quaternary, in: Capsule())
    }
}

/// The top entry and Approve, on the Lock Screen (with the headline) and in the expanded Dynamic Island (NC-4, NC-5,
/// NC-20). A Live Activity is at most ~160 pt high, so when it all doesn't fit, it shrinks and then drops the headline,
/// then gives up `top_why` line by line and a third line of `top_body` (spec NC-20 has the order); Approve always stays
/// below `top_body`.
struct Entry: View {
    let state: NeedsYouState
    var headline = false
    /// The expanded Dynamic Island shows the title in its own top row.
    var title = true

    var body: some View {
        ViewThatFits(in: .vertical) {
            if headline {
                content(headline: .headline, whyLines: 2, bodyLines: 3)
                content(headline: .footnote.weight(.semibold), whyLines: 2, bodyLines: 3)
            }
            if state.topWhy != nil {
                content(headline: nil, whyLines: 2, bodyLines: 3)
                content(headline: nil, whyLines: 1, bodyLines: 3)
            }
            content(headline: nil, whyLines: 0, bodyLines: 3)
            if state.topWhy != nil { content(headline: nil, whyLines: 1, bodyLines: 2) }
            content(headline: nil, whyLines: 0, bodyLines: 2)
        }
    }

    private func content(headline: Font?, whyLines: Int, bodyLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let headline {
                Label(cardHeadline(state.count), systemImage: "person.crop.circle.badge.exclamationmark")
                    .font(headline)
                    .foregroundStyle(Color("AccentColor"))
            }
            VStack(alignment: .leading, spacing: 2) {
                if title { Text(state.topTitle).font(.subheadline.weight(.semibold)).lineLimit(1) }
                WhyText(state: state, lines: whyLines)
                Text(state.topBody).font(.subheadline).foregroundStyle(.secondary).lineLimit(bodyLines)
            }
            ApproveButton(state: state)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Lock Screen", as: .content, using: NeedsYouAttributes()) {
    NeedsYouCard()
} contentStates: {
    NeedsYouState(count: 3, topTitle: "Command Center iOS · asks you",
                  topBody: "Should the Needs-you Card show the oldest entry or the newest one on top?", topPath: "/projects/1")
    NeedsYouState(count: 1, topTitle: "Command Center · low disk", topBody: "8 GB free", topPath: "/")
    NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you", topBody: "Bash: git push origin main",
                  topPath: "/",
                  topWhy: "Show top_why on the Needs-you Card: the why of a Command Request, or the Session's title for a prompt",
                  topApprove: .init(kind: "permission_prompt", id: "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", digest: "ab12"))
    NeedsYouState(count: 2, topTitle: "Command Center iOS · wants to run a command",
                  topBody: "cd /Users/gregoryigelmund/scm/command-center-ios && xcodegen generate · tap to see all",
                  topPath: "/",
                  topWhy: "the sandbox refused writing .claude/settings.json; needed to add a permission rule so xcodegen can run in this worktree",
                  topApprove: .init(kind: "command_request", id: "7", digest: "cd34"))
}

#Preview("Approve feedback", as: .content, using: NeedsYouAttributes()) {
    NeedsYouCard()
} contentStates: {
    previewState(.approving)
    previewState(.approved)
    previewState(.alreadyDecided)
    previewState(.failed)
}

private func previewState(_ status: NeedsYouState.ApproveStatus) -> NeedsYouState {
    var state = NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you", topBody: "Bash: git push origin main",
                              topPath: "/", topApprove: .init(kind: "permission_prompt", id: "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", digest: "ab12"))
    state.approveStatus = status
    return state
}

#Preview("Apple Watch", traits: .fixedLayout(width: 184, height: 90)) {
    WatchView(state: NeedsYouState(count: 3, topTitle: "Command Center iOS · asks you",
                                   topBody: "", topPath: "/projects/1"))
}

#Preview("Apple Watch, Approve", traits: .fixedLayout(width: 184, height: 90)) {
    WatchView(state: NeedsYouState(count: 2, topTitle: "Command Center iOS · wants to run a command",
                                   topBody: "cd /Users/gregoryigelmund/scm/command-center-ios && xcodegen generate · tap to see all",
                                   topPath: "/",
                                   topWhy: "the sandbox refused writing .claude/settings.json; needed to add a permission rule so xcodegen can run in this worktree",
                                   topApprove: .init(kind: "command_request", id: "7", digest: "cd34")))
}

#Preview("Apple Watch, Approve, short", traits: .fixedLayout(width: 184, height: 90)) {
    WatchView(state: NeedsYouState(count: 2, topTitle: "Command Center iOS · waits for you", topBody: "Bash: git push",
                                   topPath: "/", topWhy: "Show top_why on the Needs-you Card",
                                   topApprove: .init(kind: "permission_prompt", id: "0f3c2a9e-5b1d-4c7a-9e2f-6a8b1c3d4e5f", digest: "ab12")))
}
