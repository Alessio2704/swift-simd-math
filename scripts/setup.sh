#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OS="$(uname -s)"
CI_MODE=0

for arg in "$@"; do
    case "$arg" in
        --ci) CI_MODE=1 ;;
        *)
            echo "error: Unknown option '$arg'. Usage: $0 [--ci]" >&2
            exit 1
            ;;
    esac
done

echo "=== swift-simd-math Environment Setup ==="

# 1. Configure repository git hooks (developer mode only)
if [ "$CI_MODE" -eq 0 ] && git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$REPO_ROOT" config core.hooksPath .githooks
    chmod +x "$REPO_ROOT/.githooks/pre-commit" "$REPO_ROOT/.githooks/pre-push"
    if [ -d "$REPO_ROOT/scripts" ]; then
        chmod +x "$REPO_ROOT/scripts/"*.sh
    fi
    echo "✓ Configured git core.hooksPath = .githooks"
fi

# 2. Install missing dependencies (GMP, MPFR, SLEEF on Linux, SwiftLint & Periphery on macOS)
install_macos() {
    if ! command -v brew >/dev/null 2>&1; then
        echo "error: Homebrew is required on macOS to install missing packages." >&2
        echo "Install Homebrew from https://brew.sh and re-run ./scripts/setup.sh" >&2
        exit 1
    fi

    local missing=()
    command -v pkg-config >/dev/null 2>&1 || missing+=("pkg-config")
    if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists gmp); then
        brew list --formula gmp >/dev/null 2>&1 || missing+=("gmp")
    fi
    if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr); then
        brew list --formula mpfr >/dev/null 2>&1 || missing+=("mpfr")
    fi
    command -v swiftlint >/dev/null 2>&1 || missing+=("swiftlint")
    command -v periphery >/dev/null 2>&1 || missing+=("periphery")

    if [ "${#missing[@]}" -eq 0 ]; then
        echo "✓ All macOS dependencies already installed (pkg-config, gmp, mpfr, swiftlint, periphery)"
    else
        echo "Installing missing Homebrew packages: ${missing[*]}"
        if [ "$CI_MODE" -eq 1 ]; then
            HOMEBREW_NO_AUTO_UPDATE=1 brew install "${missing[@]}"
        else
            brew install "${missing[@]}"
        fi
    fi
}

install_linux() {
    local need_mpfr=0
    local need_sleef=0
    if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp); then
        need_mpfr=1
    fi
    if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists sleef); then
        need_sleef=1
    fi

    if [ "$need_mpfr" -eq 0 ] && [ "$need_sleef" -eq 0 ]; then
        echo "✓ System GMP, MPFR, and SLEEF development libraries already installed"
    else
        local sudo_cmd=""
        if [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
            sudo_cmd="sudo"
        fi

        if command -v apt-get >/dev/null 2>&1; then
            echo "Installing pkg-config, libgmp-dev, libmpfr-dev, and libsleef-dev via apt-get..."
            $sudo_cmd apt-get update -y
            $sudo_cmd apt-get install -y --no-install-recommends pkg-config libgmp-dev libmpfr-dev libsleef-dev
        elif command -v dnf >/dev/null 2>&1; then
            echo "Installing pkgconf-pkg-config, gmp-devel, and mpfr-devel via dnf..."
            $sudo_cmd dnf install -y pkgconf-pkg-config gmp-devel mpfr-devel
            $sudo_cmd dnf install -y sleef-devel || echo "note: sleef-devel not available in default dnf repos (optional)"
        elif command -v yum >/dev/null 2>&1; then
            echo "Installing pkgconfig, gmp-devel, and mpfr-devel via yum..."
            $sudo_cmd yum install -y pkgconfig gmp-devel mpfr-devel
            $sudo_cmd yum install -y sleef-devel || echo "note: sleef-devel not available in default yum repos (optional)"
        else
            echo "error: Unsupported Linux package manager. Please install pkg-config, GMP, and MPFR dev packages manually." >&2
            exit 1
        fi
    fi

    if [ "$CI_MODE" -eq 0 ]; then
        if ! command -v swiftlint >/dev/null 2>&1; then
            echo "note: swiftlint not found (optional on Linux; pre-commit skips it when absent)"
        fi
        if ! command -v periphery >/dev/null 2>&1; then
            echo "note: periphery not found (optional on Linux; pre-commit skips it when absent)"
        fi
    fi
}

case "$OS" in
    Darwin) install_macos ;;
    Linux) install_linux ;;
    *)
        echo "error: Unsupported OS '$OS'. Install pkg-config, GMP, and MPFR manually." >&2
        exit 1
        ;;
esac

# 3. Verify toolchain & native library visibility
echo ""
echo "--- Verification Summary ---"
if command -v swift >/dev/null 2>&1; then
    echo "✓ Swift:      $(swift --version 2>&1 | head -n 1) ($(uname -m))"
else
    echo "✗ Swift:      not found on PATH" >&2
    exit 1
fi

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp; then
    echo "✓ GMP:        $(pkg-config --modversion gmp)"
    echo "✓ MPFR:       $(pkg-config --modversion mpfr)"
else
    echo "✗ GMP/MPFR:   pkg-config could not locate mpfr/gmp" >&2
    exit 1
fi

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists sleef; then
    echo "✓ SLEEF:      $(pkg-config --modversion sleef)"
elif [ "$OS" = "Linux" ]; then
    echo "✗ SLEEF:      pkg-config could not locate sleef on Linux" >&2
    exit 1
fi

if command -v swiftlint >/dev/null 2>&1; then
    echo "✓ SwiftLint:  $(swiftlint version)"
elif [ "$OS" = "Darwin" ]; then
    echo "✗ SwiftLint:  not found on macOS" >&2
    exit 1
fi

if command -v periphery >/dev/null 2>&1; then
    echo "✓ Periphery:  $(periphery version)"
elif [ "$OS" = "Darwin" ]; then
    echo "✗ Periphery:  not found on macOS" >&2
    exit 1
fi

if [ "$CI_MODE" -eq 0 ]; then
    echo ""
    echo "Setup complete. Run './scripts/check-test.sh' or 'swift test -c release'."
fi
