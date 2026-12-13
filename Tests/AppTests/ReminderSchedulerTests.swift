import XCTest
@testable import MyBuddy

/// `ReminderScheduler` met een nagemaakt meldingencentrum: aanzetten vraagt toestemming, inplannen vervangt alleen de eigen meldingen,
/// opnieuw inplannen zet niets dubbel, uit of geweigerd plant niets.
@MainActor
final class ReminderSchedulerTests: XCTestCase {
    private final class Center: ReminderCenter, @unchecked Sendable {
        var authorized: Bool?
        var grantOnRequest = true
        var requests = 0
        var pending: [String] = ["iemand.anders.1"]

        func isAuthorized() async -> Bool? { authorized }
        func requestAuthorization() async -> Bool {
            requests += 1
            authorized = grantOnRequest
            return grantOnRequest
        }
        func pendingIdentifiers() async -> [String] { pending }
        func remove(_ identifiers: [String]) { pending.removeAll { identifiers.contains($0) } }
        func add(_ reminder: Reminder, calendar: Calendar) async throws { pending.append(reminder.id) }
    }

    private func freshDefaults() -> UserDefaults {
        let name = "reminder-tests-\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    private func sampleData() -> FinanceData {
        let store = AppStore(storage: nil)
        store.loadSampleData()
        return store.data
    }

    func testTurningOnAsksOnceAndSchedules() async {
        let center = Center()
        let scheduler = ReminderScheduler(center: center, defaults: freshDefaults())
        var settings = scheduler.settings
        settings.isEnabled = true
        await scheduler.update(settings, data: sampleData())
        XCTAssertEqual(center.requests, 1)
        XCTAssertEqual(scheduler.authorized, true)
        XCTAssertGreaterThan(scheduler.scheduledCount, 0, "de voorbeelddata hebben een salaris binnen 30 dagen")
        XCTAssertTrue(center.pending.contains("iemand.anders.1"), "meldingen van anderen blijven staan")
        XCTAssertEqual(center.pending.filter { $0.hasPrefix(ReminderRules.idPrefix) }.count, scheduler.scheduledCount)
    }

    func testReschedulingDoesNotDuplicate() async {
        let center = Center()
        center.authorized = true
        let scheduler = ReminderScheduler(center: center, defaults: freshDefaults())
        var settings = scheduler.settings
        settings.isEnabled = true
        let data = sampleData()
        await scheduler.update(settings, data: data)
        let first = center.pending.sorted()
        await scheduler.reschedule(data: data)
        await scheduler.reschedule(data: data)
        XCTAssertEqual(center.pending.sorted(), first)
        XCTAssertEqual(center.requests, 0, "toestemming was er al")
    }

    func testTurningOffRemovesOurReminders() async {
        let center = Center()
        center.authorized = true
        let scheduler = ReminderScheduler(center: center, defaults: freshDefaults())
        var settings = scheduler.settings
        settings.isEnabled = true
        await scheduler.update(settings, data: sampleData())
        settings.isEnabled = false
        await scheduler.update(settings, data: sampleData())
        XCTAssertEqual(center.pending, ["iemand.anders.1"])
        XCTAssertEqual(scheduler.scheduledCount, 0)
    }

    func testARefusalSchedulesNothing() async {
        let center = Center()
        center.grantOnRequest = false
        let scheduler = ReminderScheduler(center: center, defaults: freshDefaults())
        var settings = scheduler.settings
        settings.isEnabled = true
        await scheduler.update(settings, data: sampleData())
        XCTAssertEqual(scheduler.authorized, false)
        XCTAssertEqual(scheduler.scheduledCount, 0)
        XCTAssertEqual(center.pending, ["iemand.anders.1"])
    }

    func testSettingsAreKeptOnTheDevice() async {
        let defaults = freshDefaults()
        let center = Center()
        center.authorized = true
        let scheduler = ReminderScheduler(center: center, defaults: defaults)
        var settings = scheduler.settings
        settings.isEnabled = true
        settings.hour = 18
        await scheduler.update(settings, data: sampleData())
        XCTAssertEqual(ReminderScheduler(center: center, defaults: defaults).settings, settings)
    }
}
