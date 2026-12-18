#!/bin/sh
# Build the MCP Bundle (git-next.mcpb) from the current source tree.
#
# Usage: scripts/build-mcpb.sh [VERSION]
#   VERSION defaults to the "version" field in manifest.json (no leading "v").
#   Output: build/mcpb/git-next.mcpb (build/ is git-ignored).
#
# Requirements: Go (see go.mod), Node.js/npx (for the official
# @anthropic-ai/mcpb packer, which writes forward-slash zip paths and keeps
# the executable bit on the macOS/Linux binaries).
#
# The binaries match the platforms named in manifest.json:
#   bin/git-next-darwin  darwin/arm64 (Apple Silicon)
#   bin/git-next-linux   linux/amd64
#   bin/git-next.exe     windows/amd64
set -eu

cd "$(dirname "$0")/.."

MCPB_CLI_VERSION="${MCPB_CLI_VERSION:-2.1.2}"
VERSION="${1:-$(sed -n 's/^  "version": "\(.*\)",$/\1/p' manifest.json)}"
VERSION="${VERSION#v}"
[ -n "$VERSION" ] || { echo "could not determine version" >&2; exit 1; }

COMMIT="$(git rev-parse HEAD 2>/dev/null || echo none)"
# Reproducible build date: the commit time, not the wall clock.
DATE="$(git log -1 --format=%cd --date=format-local:%Y-%m-%dT%H:%M:%SZ 2>/dev/null || echo unknown)"

OUT=build/mcpb
STAGE="$OUT/stage"
rm -rf "$OUT"
mkdir -p "$STAGE/bin"

LDFLAGS="-s -w -X main.version=$VERSION -X main.commit=$COMMIT -X main.date=$DATE"

build() { # GOOS GOARCH OUTPUT
	echo "  building $1/$2 -> $3"
	CGO_ENABLED=0 GOOS="$1" GOARCH="$2" \
		go build -trimpath -buildvcs=false -ldflags "$LDFLAGS" -o "$STAGE/bin/$3" ./cmd/git-next
}
build darwin arm64 git-next-darwin
build linux amd64 git-next-linux
build windows amd64 git-next.exe

# Stage the manifest with the requested version so it always matches the
# binaries inside the bundle.
sed "s/^  \"version\": \".*\",$/  \"version\": \"$VERSION\",/" manifest.json >"$STAGE/manifest.json"
cp LICENSE "$STAGE/LICENSE"

npx -y "@anthropic-ai/mcpb@$MCPB_CLI_VERSION" pack "$STAGE" "$OUT/git-next.mcpb"
rm -rf "$STAGE"
echo "  wrote $OUT/git-next.mcpb"
