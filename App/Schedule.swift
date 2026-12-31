import Foundation

enum Group: String, CaseIterable, Identifiable {
    case work, personal, always
    var id: String { rawValue }
    var name: String {
        switch self {
        case .work: return "Work hours"
        case .personal: return "Off hours"
        case .always: return "Always"
        }
    }
}

struct Issue: LocalizedError {
    var errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct Schedule: Codable, Equatable {
    var start = 9 * 60
    var end = 17 * 60
    var days = [1, 2, 3, 4, 5]
    var work: [String] = []
    var personal: [String] = []
    var always: [String] = []

    subscript(group: Group) -> [String] {
        get {
            switch group {
            case .work: return work
            case .personal: return personal
            case .always: return always
            }
        }
        set {
            switch group {
            case .work: work = newValue
            case .personal: personal = newValue
            case .always: always = newValue
            }
        }
    }
    static let configKey = "SITE_HOURS_CONFIG"
    static let installed = URL(fileURLWithPath: "/Library/LaunchDaemons/app.sitehours.scheduler.plist")

    func group(for site: String) -> Group? {
        Group.allCases.first { self[$0].contains(site) }
    }
    mutating func move(_ site: String, to newGroup: Group?) {
        for g in Group.allCases { self[g].removeAll { $0 == site } }
        if let newGroup { self[newGroup].append(site) }
    }

    static func domain(_ input: String) throws -> String {
        let invalid = Issue("Enter a domain such as example.com.")
        let value = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let url = value.contains("://") ? value : "https://" + value
        guard let parts = URLComponents(string: url), ["http", "https"].contains(parts.scheme),
              parts.user == nil, parts.password == nil, let host = parts.url?.host else { throw invalid }
        var site = host.lowercased()
        if site.hasSuffix(".") { site.removeLast() }
        if site.hasPrefix("www.") { site.removeFirst(4) }
        let regex = #"^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{0,61}[a-z0-9]$"#
        guard site.utf8.count <= 253, site.range(of: regex, options: .regularExpression) != nil else { throw invalid }
        return site
    }

    func validated() throws -> Schedule {
        guard !days.isEmpty, Set(days).count == days.count, days.allSatisfy({ (1...7).contains($0) }) else {
            throw Issue("Select at least one workday.")
        }
        guard start != end, (0..<1440).contains(start), (0..<1440).contains(end) else {
            throw Issue("Choose different start and end times.")
        }
        var seen = Set<String>()
        for site in work + personal + always {
            guard try Self.domain(site) == site, seen.insert(site).inserted else {
                throw Issue("Each site can only appear in one list.")
            }
        }
        if try JSONEncoder().encode(self).count > 24000 { throw Issue("The website lists are too long. Remove a few sites.") }
        return self
    }

    func isWork(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        let c = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        var day = ((c.weekday! + 5) % 7) + 1
        let m = c.hour! * 60 + c.minute!
        if start > end && m < end { day = day == 1 ? 7 : day - 1 }
        return days.contains(day) && (start > end ? (m >= start || m < end) : (m >= start && m < end))
    }

    static func read(_ data: Data?) throws -> Schedule {
        guard let data else { return Schedule() }
        guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String:Any],
              plist["Label"] as? String == "app.sitehours.scheduler" else {
            throw Issue("The installed service could not be recognized.")
        }
        guard let settings = (plist["EnvironmentVariables"] as? [String:String])?[configKey] else {
            throw Issue("The saved schedule is missing its settings.")
        }
        return try JSONDecoder().decode(Schedule.self, from: Data(settings.utf8)).validated()
    }

    func plist() throws -> Data {
        _ = try validated()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = String(decoding: try encoder.encode(self), as: UTF8.self)
        let folder = "/Library/Application Support/Site Hours"
        let job: [String:Any] = [
            "Label": "app.sitehours.scheduler",
            "ProgramArguments": ["/usr/bin/perl", "-T", folder + "/schedule.pl", "apply"],
            "RunAtLoad": true, "StartInterval": 60,
            "StandardErrorPath": folder + "/last-error.log",
            "EnvironmentVariables": [Self.configKey: json],
            "StartCalendarInterval": [start, end].map { ["Hour": $0/60, "Minute": $0%60] }
        ]
        return try PropertyListSerialization.data(fromPropertyList: job, format: .xml, options: 0)
    }
}
