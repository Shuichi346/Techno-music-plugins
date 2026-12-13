#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
app="$PWD/build/release/AcidCircuit.app"
mode=${1:-run}
case "$mode" in
    run|--verify|--debug|--logs|--telemetry) ;;
    *) echo "Usage: $0 [--verify|--debug|--logs|--telemetry]" >&2; exit 2 ;;
esac

# Ask this build to quit normally so AppKit can offer to save pending edits.
if pgrep -x AcidCircuit >/dev/null; then
    /usr/bin/osascript -l JavaScript - "$app" <<'JXA'
ObjC.import("AppKit")
function run(args) {
    const apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier("org.acidcircuit.app")
    for (let i = 0; i < apps.count; ++i) {
        const app = apps.objectAtIndex(i)
        if (ObjC.unwrap(app.bundleURL.path) !== args[0]) continue
        app.terminate
        for (let n = 0; n < 300 && !app.isTerminated; ++n) delay(0.1)
        if (!app.isTerminated) throw Error("Acid Circuit is still open. Build cancelled.")
    }
}
JXA
fi

./script/build.sh app
if [[ "$mode" == --debug ]]; then
    exec lldb -- "$app/Contents/MacOS/AcidCircuit"
fi

/usr/bin/open -n "$app"
case "$mode" in
    --verify)
        sleep 2
        pgrep -x AcidCircuit >/dev/null
        ps -ax -o comm= | grep -Fx "$app/Contents/MacOS/AcidCircuit" >/dev/null
        ;;
    --logs) exec /usr/bin/log stream --info --style compact --predicate 'process == "AcidCircuit"' ;;
    --telemetry) exec /usr/bin/log stream --info --style compact --predicate 'subsystem == "org.acidcircuit.app"' ;;
esac
