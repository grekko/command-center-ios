import ActivityKit
import CompanionKit
import SwiftUI
import WidgetKit

@main
struct NeedsYouCardBundle: WidgetBundle {
    var body: some Widget { NeedsYouCard() }
}

/// The Needs-you Card (spec NC-4…6): how many Needs you entries are open and the top one.
/// Tapping it opens the top entry's page through the app's `cc-ios://` link.
struct NeedsYouCard: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NeedsYouAttributes.self) { context in
            LockScreenView(state: context.state)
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
                DynamicIslandExpandedRegion(.bottom) {
                    Entry(state: state)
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
        }
    }
}

struct LockScreenView: View {
    let state: NeedsYouState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(headline, systemImage: "person.crop.circle.badge.exclamationmark")
                .font(.headline)
                .foregroundStyle(Color("AccentColor"))
            Entry(state: state)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private var headline: String {
        String(localized: "\(state.count) need you", comment: "card.count: Needs-you Card headline; plural one is \"1 needs you\"")
    }
}

struct Entry: View {
    let state: NeedsYouState

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.topTitle).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(state.topBody).font(.subheadline).foregroundStyle(.secondary).lineLimit(3)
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
}
