#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
build_dir=build/release
variant=${1:-all}

usage() {
    echo "Usage: $0 [all|app|vst3]"
}

if (( $# > 1 )); then
    usage >&2
    exit 2
fi
case "$variant" in
    all)  targets=(all) ;;
    app)  targets=(AcidCircuitApp circuit_tests circuit_midi_tests circuit_app_tests) ;;
    vst3) targets=(AcidCircuit circuit_tests circuit_host) ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

cmake -S AcidCircuit -B "$build_dir" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build "$build_dir" --parallel 6 --target "${targets[@]}"
if [[ "$variant" == all ]]; then
    ctest --test-dir "$build_dir" --output-on-failure --no-tests=error
else
    ctest --test-dir "$build_dir" --output-on-failure --no-tests=error -L "^$variant$"
fi

for extension in app vst3; do
    if [[ "$variant" == all || "$variant" == "$extension" ]]; then
        echo "Built and verified: $PWD/$build_dir/AcidCircuit.$extension"
    fi
done
