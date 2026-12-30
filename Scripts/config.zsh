# Run from the repository root. Keep compiler output off the startup disk where possible.
set -eu
zstd_root="${ZSTD_ROOT:-$(brew --prefix zstd)}"
sodium_root="${SODIUM_ROOT:-$(brew --prefix libsodium)}"
[[ -f "$zstd_root/lib/libzstd.a" ]] || { echo 'Install zstd with Homebrew or set ZSTD_ROOT.' >&2; exit 1; }
mkdir -p .build
swift_options=(-module-cache-path "$PWD/.build/modules" -I Sources/CZstd -I "$zstd_root/include" -I "$sodium_root/include" -target "$(uname -m)-apple-macosx$(sw_vers -productVersion | cut -d. -f1).0")
core_files=(Sources/Core/*.swift)
archives=("$zstd_root/lib/libzstd.a" "$sodium_root/lib/libsodium.a")
