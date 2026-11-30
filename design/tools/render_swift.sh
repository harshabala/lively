#!/bin/zsh
# Render every SwiftUI screen and component offscreen (light + dark) to design/renders/.
# Test-target harness only: Tests/LivelyTests/RenderHarness. Never launches the app,
# never orders a window on screen, never asks for a permission.
#   design/tools/render_swift.sh            # everything (~2 min)
#   design/tools/render_swift.sh library    # only jobs whose name contains "library"
set -euo pipefail
cd "$(dirname "$0")/../.."
# Command Line Tools only: the swift-testing macro plugin lives in a sub-folder swift test does not search.
PLUGIN=/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
EXTRA=()
[[ -d $PLUGIN ]] && EXTRA=(-Xswiftc -plugin-path -Xswiftc $PLUGIN)
[[ -z "${1:-}" ]] && rm -f design/renders/*.png design/renders/manifest.json
LIVELY_RENDER_DIR="$PWD/design/renders" LIVELY_PERF_MODE=render LIVELY_RENDER_ONLY="${1:-}" \
  swift test "${EXTRA[@]}" --filter RenderHarness
