import ActivityKit
import Foundation
import IzsuKit

enum LiveActivities {
    static var isAvailable: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    static func isRunning(_ outage: Outage) -> Bool {
        Activity<OutageActivityAttributes>.activities.contains {
            $0.attributes.outageID == outage.id && $0.activityState == .active
        }
    }

    static func start(_ outage: Outage) throws {
        let attributes = OutageActivityAttributes(outageID: outage.id, district: outage.districtName,
                                                  areas: outage.areaList, title: outage.title)
        let state = OutageActivityAttributes.ContentState(start: outage.start, end: outage.end)
        _ = try Activity.request(attributes: attributes, content: .init(state: state, staleDate: outage.end))
    }

    static func stop(_ outage: Outage) async {
        for activity in Activity<OutageActivityAttributes>.activities where activity.attributes.outageID == outage.id {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Follows İZSU's revised estimates and ends activities whose outage is gone.
    static func sync(with outages: [Outage]) async {
        for activity in Activity<OutageActivityAttributes>.activities {
            if let outage = outages.first(where: { $0.id == activity.attributes.outageID }) {
                let state = OutageActivityAttributes.ContentState(start: outage.start, end: outage.end)
                await activity.update(.init(state: state, staleDate: outage.end))
            } else {
                await activity.end(nil, dismissalPolicy: .default)
            }
        }
    }
}
