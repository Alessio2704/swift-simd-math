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

# 2. Install missing dependencies (GMP, MPFR, inline SLEEF on Linux, SwiftLint & Periphery on macOS)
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
    if ! (command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr && pkg-config --atleast-version=4.2.0 mpfr); then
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

install_sleef_inline_header() {
    local sudo_cmd="$1"
    local header_path="/usr/local/include/sleefinline_advsimd.h"
    local sleef_tag="3.9.0"

    if [ -f "$header_path" ]; then
        echo "✓ Header-inlined SLEEF already installed ($header_path)"
        return
    fi

    if command -v apt-get >/dev/null 2>&1; then
        $sudo_cmd apt-get update -y
        $sudo_cmd apt-get install -y --no-install-recommends git cmake ninja-build ca-certificates
    elif command -v dnf >/dev/null 2>&1; then
        $sudo_cmd dnf install -y git cmake ninja-build ca-certificates
    elif command -v yum >/dev/null 2>&1; then
        $sudo_cmd yum install -y git cmake ninja-build ca-certificates
    else
        echo "error: Unsupported Linux package manager for building SLEEF inline headers." >&2
        exit 1
    fi

    echo "Building and installing SLEEF ${sleef_tag} inline header ($header_path)..."
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    git clone --depth 1 --branch "$sleef_tag" https://github.com/shibatch/sleef.git "$tmp_dir/sleef"
    cmake -S "$tmp_dir/sleef" -B "$tmp_dir/build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DSLEEF_BUILD_INLINE_HEADERS=ON \
        -DSLEEF_BUILD_TESTS=OFF \
        -DSLEEF_BUILD_SCALAR_LIB=OFF \
        -DSLEEF_BUILD_QUAD=OFF \
        -DSLEEF_BUILD_DFT=OFF \
        -DSLEEF_BUILD_GNUABI_LIBS=OFF \
        -DSLEEF_BUILD_SHARED_LIBS=OFF
    cmake --build "$tmp_dir/build"
    local built_header
    built_header="$(find "$tmp_dir/build" -name 'sleefinline_advsimd.h' | head -n 1)"
    if [ -z "$built_header" ]; then
        rm -rf "$tmp_dir"
        echo "error: Failed to generate sleefinline_advsimd.h from SLEEF ${sleef_tag}" >&2
        exit 1
    fi
    $sudo_cmd mkdir -p /usr/local/include
    $sudo_cmd cp "$built_header" "$header_path"
    rm -rf "$tmp_dir"
    echo "✓ Installed $header_path (SLEEF ${sleef_tag})"
}

install_linux() {
    local sudo_cmd=""
    if [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
        sudo_cmd="sudo"
    fi

    if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr; then
        echo "✓ System GMP and MPFR development libraries already installed"
    else
        if command -v apt-get >/dev/null 2>&1; then
            echo "Installing pkg-config, libgmp-dev, and libmpfr-dev via apt-get..."
            $sudo_cmd apt-get update -y
            $sudo_cmd apt-get install -y --no-install-recommends pkg-config libgmp-dev libmpfr-dev
        elif command -v dnf >/dev/null 2>&1; then
            echo "Installing pkgconf-pkg-config, gmp-devel, and mpfr-devel via dnf..."
            $sudo_cmd dnf install -y pkgconf-pkg-config gmp-devel mpfr-devel
        elif command -v yum >/dev/null 2>&1; then
            echo "Installing pkgconfig, gmp-devel, and mpfr-devel via yum..."
            $sudo_cmd yum install -y pkgconfig gmp-devel mpfr-devel
        else
            echo "error: Unsupported Linux package manager. Please install pkg-config, GMP, and MPFR dev packages manually." >&2
            exit 1
        fi
    fi

    install_sleef_inline_header "$sudo_cmd"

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

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists mpfr gmp && pkg-config --atleast-version=4.2.0 mpfr; then
    echo "✓ GMP:        $(pkg-config --modversion gmp)"
    echo "✓ MPFR:       $(pkg-config --modversion mpfr)"
else
    echo "✗ GMP/MPFR:   GMP and GNU MPFR >= 4.2.0 via pkg-config are required" >&2
    exit 1
fi

if [ -f /usr/local/include/sleefinline_advsimd.h ]; then
    sleef_ver="$(grep -m1 'generated by SLEEF' /usr/local/include/sleefinline_advsimd.h | sed -E 's/.*SLEEF //' || echo "inline")"
    echo "✓ SLEEF:      ${sleef_ver} (header-inlined /usr/local/include/sleefinline_advsimd.h)"
elif [ "$OS" = "Linux" ]; then
    echo "✗ SLEEF:      /usr/local/include/sleefinline_advsimd.h not found on Linux" >&2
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
