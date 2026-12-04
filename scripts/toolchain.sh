# Sourced by the build scripts. Picks a macOS SDK that the installed Swift compiler can read.
# On this Mac the default SDK (27.0) was built by a newer Swift than the compiler (6.3.3),
# so swiftc refuses it; the 26.x SDK works. Override with BREATH_SDK=/path/to/MacOSX.sdk.
pick_sdk() {
  if [ -n "${BREATH_SDK:-}" ]; then echo "$BREATH_SDK"; return; fi
  local dev; dev="$(xcode-select -p)"
  local compiler; compiler="$(swiftc --version 2>&1 | sed -n 's/.*swiftlang-\([0-9]*\.[0-9]*\).*/\1/p' | head -1)"
  for sdk in $(ls -d "$dev"/SDKs/MacOSX[0-9]*.sdk "$dev"/Platforms/MacOSX.platform/Developer/SDKs/MacOSX[0-9]*.sdk 2>/dev/null | sort -rV); do
    local built; built="$(sed -n 's/.*swift-compiler-version: .*swiftlang-\([0-9]*\.[0-9]*\).*/\1/p' \
      "$sdk/usr/lib/swift/Swift.swiftmodule/arm64e-apple-macos.swiftinterface" 2>/dev/null | head -1)"
    # An SDK is readable when it was built by the same or an older Swift than the compiler.
    if [ -n "$built" ] && [ "$(printf '%s\n%s\n' "$built" "$compiler" | sort -V | tail -1)" = "$compiler" ]; then
      echo "$sdk"; return
    fi
  done
  xcrun --show-sdk-path
}
export SDKROOT="$(pick_sdk)"
# Host architecture for tests; build-app.sh builds both architectures itself.
HOST_ARCH="$(uname -m)"
SWIFTC_FLAGS="-sdk $SDKROOT -target $HOST_ARCH-apple-macos14.0"
