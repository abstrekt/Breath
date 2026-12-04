# Contributing

Thanks for helping. Breath is small on purpose: one job (help you take a few calm breaths), done
quietly.

## Reporting how it works on your Mac

Open an issue with the **Mac report** template, or include:

- Mac model and chip (Apple menu › About This Mac)
- macOS version
- What happened, and what you expected
- The log: `log show --last 10m --predicate 'subsystem == "io.github.abstrekt.breath"' --info`

## Code

1. Build with `scripts/build-app.sh` and run the tests with `scripts/test.sh`.
2. Put timing and scheduling rules in `Sources/BreathCore` with a unit test; keep UI code in
   `Sources/Breath`.
3. Keep changes small and readable: plain AppKit and SwiftUI, no dependencies.
4. Write your own code and artwork. Don't copy from other breathing apps.
