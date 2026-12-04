import Foundation
@testable import BreathCore

struct TechniqueTests {
    func cycleDurations() {
        expect(Technique.box.cycleDuration == 16)
        expect(Technique.relax478.cycleDuration == 19)
        expect(Technique.coherent.cycleDuration == 11)
        expect(Technique.physiologicalSigh.cycleDuration == 11)
    }

    func coherentHasNoHolds() {
        expect(Technique.coherent.phases.map(\.kind) == [.inhale, .exhale])
    }

    func sighHasTopUpBeforeLongExhale() {
        let p = Technique.physiologicalSigh.phases
        expect(p.map(\.kind) == [.inhale, .topUp, .exhale])
        expect(p[2].duration > p[0].duration)  // exhale longer than the main inhale
        expect(p[1].duration < p[0].duration)  // top-up is short
    }
}

struct SessionLengthTests {
    func breathsIsExact() {
        expect(SessionLength.breaths(5).breathCount(for: .box) == 5)
    }

    func minutesRoundsUpToWholeBreaths() {
        // 1 min of box (16 s/breath) = 3.75 breaths → finish the 4th.
        expect(SessionLength.minutes(1).breathCount(for: .box) == 4)
        // 2 min of 4-7-8 (19 s) = 6.3 → 7.
        expect(SessionLength.minutes(2).breathCount(for: .relax478) == 7)
    }

    func zeroIsClampedToOne() {
        expect(SessionLength.breaths(0).breathCount(for: .box) == 1)
        expect(SessionLength.minutes(0).breathCount(for: .coherent) == 6)
    }
}

struct BreathClockTests {
    func boxPhasesInOrder() {
        let clock = BreathClock(technique: .box, length: .breaths(2))
        expect(clock.state(at: 0).phase == .inhale)
        expect(clock.state(at: 4.1).phase == .holdFull)
        expect(clock.state(at: 8.1).phase == .exhale)
        expect(clock.state(at: 12.1).phase == .holdEmpty)
        expect(clock.state(at: 16.1).phase == .inhale)
        expect(clock.state(at: 16.1).breathNumber == 2)
    }

    func inhaleGrowsExhaleShrinks() {
        let clock = BreathClock(technique: .coherent, length: nil)
        expect(clock.state(at: 0).scale == 0)
        expect(clock.state(at: 2).scale < clock.state(at: 4).scale)
        expect(abs(clock.state(at: 5.49).scale - 1) < 0.001)
        expect(clock.state(at: 7).scale > clock.state(at: 9).scale)
    }

    func holdKeepsScale() {
        let clock = BreathClock(technique: .box, length: nil)
        expect(clock.state(at: 5).scale == 1)
        expect(clock.state(at: 7).scale == 1)
        expect(clock.state(at: 13).scale == 0)
    }

    func sighTopUpContinuesFromPartialInhale() {
        let clock = BreathClock(technique: .physiologicalSigh, length: nil)
        let endOfInhale = clock.state(at: 2.999).scale
        expect(abs(endOfInhale - 0.8) < 0.001)
        let topUp = clock.state(at: 3.5)
        expect(topUp.phase == .topUp)
        expect(topUp.scale > 0.8 && topUp.scale < 1)
    }

    func sessionStopsAfterBreaths() {
        let clock = BreathClock(technique: .box, length: .breaths(3))
        expect(clock.totalDuration == 48)
        expect(clock.state(at: 47.9).isFinished == false)
        expect(clock.state(at: 48).isFinished)
    }

    func sessionStopsAfterMinutesAtBreathBoundary() {
        let clock = BreathClock(technique: .box, length: .minutes(1))
        expect(clock.state(at: 60).isFinished == false)  // mid 4th breath
        expect(clock.state(at: 64).isFinished)
    }

    func continuousNeverFinishes() {
        let clock = BreathClock(technique: .box, length: nil)
        expect(clock.totalDuration == nil)
        expect(clock.state(at: 100_000).isFinished == false)
    }

    func countdownLabel() {
        let clock = BreathClock(technique: .relax478, length: nil)
        expect(clock.state(at: 0.2).secondsLeftInPhase == 4)
        expect(clock.state(at: 4.5).secondsLeftInPhase == 7)
    }
}

struct QuietHoursTests {
    func sameDayRange() {
        let q = QuietHours(enabled: true, startMinute: 12 * 60, endMinute: 13 * 60)
        expect(q.contains(minuteOfDay: 12 * 60))
        expect(q.contains(minuteOfDay: 12 * 60 + 59))
        expect(!q.contains(minuteOfDay: 13 * 60))
        expect(!q.contains(minuteOfDay: 11 * 60 + 59))
    }

    func rangeCrossingMidnight() {
        let q = QuietHours(enabled: true, startMinute: 22 * 60, endMinute: 7 * 60)
        expect(q.contains(minuteOfDay: 23 * 60))
        expect(q.contains(minuteOfDay: 0))
        expect(q.contains(minuteOfDay: 6 * 60 + 59))
        expect(!q.contains(minuteOfDay: 7 * 60))
        expect(!q.contains(minuteOfDay: 12 * 60))
    }

    func disabledOrEmptyNeverQuiet() {
        expect(!QuietHours(enabled: false, startMinute: 0, endMinute: 1439).contains(minuteOfDay: 5))
        expect(!QuietHours(enabled: true, startMinute: 600, endMinute: 600).contains(minuteOfDay: 600))
    }

    func usesCalendarTime() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let date = cal.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 23, minute: 30))!
        let q = QuietHours(enabled: true, startMinute: 22 * 60, endMinute: 7 * 60)
        expect(q.contains(date, calendar: cal))
    }
}

struct ReminderPolicyTests {
    let noQuiet = QuietHours(enabled: false, startMinute: 0, endMinute: 0)

    func intervals() {
        expect(ReminderPolicy.interval(value: 20, unit: .minutes) == 1200)
        expect(ReminderPolicy.interval(value: 2, unit: .hours) == 7200)
        expect(ReminderPolicy.interval(value: 0, unit: .minutes) == 60)
    }

    func decisions() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let night = cal.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 23))!
        let noon = cal.date(from: DateComponents(year: 2026, month: 11, day: 11, hour: 12))!
        let quiet = QuietHours(enabled: true, startMinute: 22 * 60, endMinute: 7 * 60)

        expect(ReminderPolicy.decide(at: noon, paused: false, sessionRunning: false,
                                      quietHours: quiet, calendar: cal) == .notify)
        expect(ReminderPolicy.decide(at: night, paused: false, sessionRunning: false,
                                      quietHours: quiet, calendar: cal) == .skipQuietHours)
        expect(ReminderPolicy.decide(at: noon, paused: true, sessionRunning: false,
                                      quietHours: noQuiet, calendar: cal) == .skipPaused)
        expect(ReminderPolicy.decide(at: noon, paused: false, sessionRunning: true,
                                      quietHours: noQuiet, calendar: cal) == .skipSessionRunning)
    }

    func unitRawValuesAreStable() {
        expect(IntervalUnit(rawValue: "Hours") == .hours)
        expect(IntervalUnit(rawValue: "Minutes") == .minutes)
    }
}
