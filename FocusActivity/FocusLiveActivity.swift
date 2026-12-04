import ActivityKit
import SwiftUI
import WidgetKit

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenView(context: context)
                .padding(Theme.spaceL)
                .activityBackgroundTint(Theme.sky)
                .activitySystemActionForegroundColor(Theme.starlight)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PhaseIcon(phase: context.state.phase)
                        .font(.title2)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountdownText(endsAt: context.state.endsAt, stale: context.isStale)
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(Theme.link)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title).font(.headline)
                        Text(context.state.detail).font(.caption).foregroundStyle(Theme.skyMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                PhaseIcon(phase: context.state.phase)
            } compactTrailing: {
                CountdownText(endsAt: context.state.endsAt, stale: context.isStale)
                    .monospacedDigit()
                    .frame(maxWidth: 56)
                    .foregroundStyle(Theme.link)
            } minimal: {
                PhaseIcon(phase: context.state.phase)
            }
        }
    }
}

private struct LockScreenView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        HStack(spacing: Theme.spaceM) {
            PhaseIcon(phase: context.state.phase)
                .font(.title)
                .frame(width: 44, height: 44)
                .background(Theme.skyHigh, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.subject).font(.caption).foregroundStyle(Theme.skyMuted)
                Text(context.state.title).font(.headline).foregroundStyle(Theme.starlight)
                Text(context.state.detail).font(.caption).foregroundStyle(Theme.skyMuted)
            }
            Spacer(minLength: 0)
            CountdownText(endsAt: context.state.endsAt, stale: context.isStale)
                .font(.title.monospacedDigit().weight(.semibold))
                .foregroundStyle(Theme.link)
        }
    }
}

private struct PhaseIcon: View {
    let phase: String

    var body: some View {
        Image(systemName: symbol)
            .foregroundStyle(Theme.link)
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch phase {
        case "rest": "cup.and.saucer.fill"
        case "prayer": "moon.stars.fill"
        case "paused": "pause.fill"
        default: "sparkles"
        }
    }
}

private struct CountdownText: View {
    let endsAt: Date?
    let stale: Bool

    var body: some View {
        if let endsAt, !stale, endsAt > .now {
            Text(timerInterval: Date.now...endsAt, countsDown: true)
                .multilineTextAlignment(.trailing)
        } else {
            Text("--:--")
        }
    }
}
