import Foundation

@main
struct Tests {
    static func main() throws {
        var config = Schedule()
        precondition(config.work.isEmpty && config.personal.isEmpty && config.always.isEmpty)
        let normalized = try Schedule.domain("https://WWW.Example.org/feed?topic=weather")
        precondition(normalized == "example.org")
        for value in ["example", "*.example.com", "127.0.0.1", "a..com", "site.com; echo text", "site.com\nother.com", "file:///test", "user:pass@example.org"] {
            precondition((try? Schedule.domain(value)) == nil)
        }
        config.work = ["news.example.org"]
        config.personal = ["chat.example.org"]
        config.always = ["games.example.org"]
        config.move("games.example.org", to: .work)
        precondition(config.always.isEmpty && config.group(for: "games.example.org") == .work)
        config.move("games.example.org", to: .always)
        let data = try config.plist()
        let read = try Schedule.read(data)
        precondition(read == config)
        try data.write(to: URL(fileURLWithPath: ".build/test.plist"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let monday = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        for i in 0..<10080 {
            let time = monday.addingTimeInterval(Double(i * 60))
            precondition(config.isWork(time, calendar: calendar) == (i / 1440 < 5 && (540..<1020).contains(i % 1440)))
        }
        config.days = [7]
        config.start = 22*60
        config.end = 6*60
        precondition(config.isWork(monday, calendar: calendar))
        precondition(!config.isWork(monday.addingTimeInterval(21600), calendar: calendar))
        config.days = []
        precondition((try? config.validated()) == nil)
        print("Settings, domain normalization and weekly schedule passed.")
    }
}
