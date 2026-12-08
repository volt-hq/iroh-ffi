#!/usr/bin/env bash
# Use the owned runner's installed toolchain without changing rustup defaults,
# Xcode selection or ~/.cargo/bin. The binary-download action supplies Intel
# cargo-make on ARM64; a pinned source install avoids that dependency on Rosetta.
set -euo pipefail

test "$(uname -m)" = arm64
test "${DEVELOPER_DIR:?}" = /Applications/Xcode-27.2.0.app/Contents/Developer
xcodebuild -version | grep -Fx 'Xcode 27.2'
# Use the pinned rustup toolchain, the same Rust as the npm artifact. Rust
# 1.97.1's strip leaves a mis-aligned LINKEDIT string pool that macOS 27 dyld
# rejects in host proc-macro dylibs built against the Xcode 27 SDK. Homebrew
# Rust precedes rustup on PATH, so put the toolchain's bin first. Verify the
# exact compiler and Apple targets; never update channels or change the
# runner's default toolchain.
rust_toolchain=1.99.1
apple_targets="aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios aarch64-apple-darwin aarch64-apple-ios-macabi"
toolchain_bin=$(dirname "$(rustup which --toolchain "$rust_toolchain" rustc)")
export PATH="$toolchain_bin:$PATH"
echo "$toolchain_bin" >> "${GITHUB_PATH:?}"
rustc --version | grep -Fx 'rustc 1.99.1 (58cf8f9c3 2026-10-13)'
for target in $apple_targets; do
  sysroot=$(rustc --print target-libdir --target "$target")
  compgen -G "$sysroot/libstd-*.rlib" > /dev/null || {
    echo "Missing Rust target $target; on the runner run:" >&2
    echo "  rustup target add --toolchain $rust_toolchain $apple_targets" >&2
    exit 1
  }
done

tool_root="${RUNNER_TEMP:?}/volt-swift-tools"
cargo install cargo-make --version 0.37.24 --locked --root "$tool_root"
"$tool_root/bin/cargo-make" make --version
echo "$tool_root/bin" >> "${GITHUB_PATH:?}"
