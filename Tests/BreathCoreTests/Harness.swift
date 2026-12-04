import Foundation

// A tiny check harness so the tests run without XCTest or Swift Testing.
// (This Mac's Command Line Tools ship mismatched SwiftPM and Swift Testing builds.)

nonisolated(unsafe) var failures: [String] = []

func expect(_ condition: @autoclosure () -> Bool, _ file: StaticString = #fileID, _ line: UInt = #line) {
    if !condition() { failures.append("\(file):\(line)") }
}

/// Every test case, by name. Add new cases here.
let allCases: [(String, () -> Void)] = [
    ("Technique: cycle durations", { TechniqueTests().cycleDurations() }),
    ("Technique: coherent has no holds", { TechniqueTests().coherentHasNoHolds() }),
    ("Technique: sigh top-up before long exhale", { TechniqueTests().sighHasTopUpBeforeLongExhale() }),
    ("SessionLength: breaths is exact", { SessionLengthTests().breathsIsExact() }),
    ("SessionLength: minutes round up to whole breaths", { SessionLengthTests().minutesRoundsUpToWholeBreaths() }),
    ("SessionLength: zero clamped", { SessionLengthTests().zeroIsClampedToOne() }),
    ("BreathClock: box phases in order", { BreathClockTests().boxPhasesInOrder() }),
    ("BreathClock: inhale grows, exhale shrinks", { BreathClockTests().inhaleGrowsExhaleShrinks() }),
    ("BreathClock: hold keeps scale", { BreathClockTests().holdKeepsScale() }),
    ("BreathClock: sigh top-up continues", { BreathClockTests().sighTopUpContinuesFromPartialInhale() }),
    ("BreathClock: stops after N breaths", { BreathClockTests().sessionStopsAfterBreaths() }),
    ("BreathClock: stops after minutes at breath boundary", { BreathClockTests().sessionStopsAfterMinutesAtBreathBoundary() }),
    ("BreathClock: continuous never finishes", { BreathClockTests().continuousNeverFinishes() }),
    ("BreathClock: countdown label", { BreathClockTests().countdownLabel() }),
    ("QuietHours: same-day range", { QuietHoursTests().sameDayRange() }),
    ("QuietHours: crossing midnight", { QuietHoursTests().rangeCrossingMidnight() }),
    ("QuietHours: disabled or empty", { QuietHoursTests().disabledOrEmptyNeverQuiet() }),
    ("QuietHours: uses calendar time", { QuietHoursTests().usesCalendarTime() }),
    ("ReminderPolicy: intervals", { ReminderPolicyTests().intervals() }),
    ("ReminderPolicy: decisions", { ReminderPolicyTests().decisions() }),
    ("ReminderPolicy: unit raw values are stable", { ReminderPolicyTests().unitRawValuesAreStable() }),
]

/// Runs one case; returns the failed check locations.
func runCase(_ body: () -> Void) -> [String] {
    failures = []
    body()
    return failures
}
