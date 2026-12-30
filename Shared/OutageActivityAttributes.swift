import ActivityKit
import Foundation

struct OutageActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
    }

    var outageID: String
    var district: String
    var areas: String
    var title: String
}
