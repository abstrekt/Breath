#if canImport(Testing) && !BREATH_PLAIN_RUNNER
import Testing

// Lets `swift test` run the same cases through Swift Testing.
@Test(arguments: allCases.map(\.0))
func breathCore(_ name: String) {
    let body = allCases.first { $0.0 == name }!.1
    let failed = runCase(body)
    #expect(failed.isEmpty, "failed checks: \(failed)")
}
#endif
