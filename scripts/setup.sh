#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=scripts/common.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

CI_MODE=0
APT_UPDATED=0
SLEEF_TMP_DIR=""
trap '[ -n "${SLEEF_TMP_DIR:-}" ] && rm -rf "$SLEEF_TMP_DIR"' EXIT

apt_update_once() {
    local sudo_cmd="$1"
    if [ "$APT_UPDATED" -eq 0 ]; then
        $sudo_cmd apt-get -o Acquire::http::Timeout=15 -o Acquire::Retries=3 update -y
        APT_UPDATED=1
    fi
}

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

# 2. Install missing dependencies (GMP, MPFR, Boost, inline SLEEF on Linux/Windows, SwiftLint & Periphery on macOS)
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
    find_boost_header >/dev/null 2>&1 || brew list --formula boost >/dev/null 2>&1 || missing+=("boost")
    command -v swiftlint >/dev/null 2>&1 || missing+=("swiftlint")
    command -v periphery >/dev/null 2>&1 || missing+=("periphery")

    if [ "${#missing[@]}" -eq 0 ]; then
        echo "✓ All macOS dependencies already installed (pkg-config, gmp, mpfr, boost, swiftlint, periphery)"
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
    local header_name="$SLEEF_HEADER"
    local header_path="/usr/local/include/${header_name}"
    local sleef_tag="3.9.0"

    if [ -f "$header_path" ]; then
        echo "✓ Header-inlined SLEEF already installed ($header_path)"
        return
    fi

    if command -v apt-get >/dev/null 2>&1; then
        apt_update_once "$sudo_cmd"
        $sudo_cmd apt-get -o Acquire::http::Timeout=15 -o Acquire::Retries=3 install -y --no-install-recommends git cmake ninja-build ca-certificates
    elif command -v dnf >/dev/null 2>&1; then
        $sudo_cmd dnf install -y git cmake ninja-build ca-certificates
    elif command -v yum >/dev/null 2>&1; then
        $sudo_cmd yum install -y git cmake ninja-build ca-certificates
    else
        echo "error: Unsupported Linux package manager for building SLEEF inline headers." >&2
        exit 1
    fi

    local cmake_compiler_args=()
    if command -v clang >/dev/null 2>&1 && command -v clang++ >/dev/null 2>&1; then
        cmake_compiler_args=(-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++)
    fi

    echo "Building and installing SLEEF ${sleef_tag} inline header ($header_path)..."
    SLEEF_TMP_DIR="$(mktemp -d)"
    git clone --depth 1 --branch "$sleef_tag" https://github.com/shibatch/sleef.git "$SLEEF_TMP_DIR/sleef"
    cmake -S "$SLEEF_TMP_DIR/sleef" -B "$SLEEF_TMP_DIR/build" -G Ninja \
        ${cmake_compiler_args[@]+"${cmake_compiler_args[@]}"} \
        -DCMAKE_BUILD_TYPE=Release \
        -DSLEEF_BUILD_INLINE_HEADERS=ON \
        -DSLEEF_BUILD_TESTS=OFF \
        -DSLEEF_BUILD_SCALAR_LIB=OFF \
        -DSLEEF_BUILD_QUAD=OFF \
        -DSLEEF_BUILD_DFT=OFF \
        -DSLEEF_BUILD_GNUABI_LIBS=OFF \
        -DSLEEF_BUILD_SHARED_LIBS=OFF
    cmake --build "$SLEEF_TMP_DIR/build"
    local built_header
    built_header="$(find "$SLEEF_TMP_DIR/build" -name "$header_name" | head -n 1)"
    if [ -z "$built_header" ]; then
        echo "error: Failed to generate ${header_name} from SLEEF ${sleef_tag}" >&2
        exit 1
    fi
    $sudo_cmd mkdir -p /usr/local/include
    $sudo_cmd cp "$built_header" "$header_path"
    rm -rf "$SLEEF_TMP_DIR"
    SLEEF_TMP_DIR=""
    echo "✓ Installed $header_path (SLEEF ${sleef_tag})"
}

install_linux() {
    local sudo_cmd=""
    if [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
        sudo_cmd="sudo"
    fi

    local has_boost=0
    if find_boost_header >/dev/null 2>&1; then
        has_boost=1
    fi
    local has_cxx=0
    if command -v g++ >/dev/null 2>&1 || command -v clang++ >/dev/null 2>&1; then
        has_cxx=1
    fi

    if has_pkg_config_gmp_mpfr && [ "$has_boost" -eq 1 ] && [ "$has_cxx" -eq 1 ]; then
        echo "✓ System GMP, MPFR, Boost, and C++ toolchain already installed"
    else
        if command -v apt-get >/dev/null 2>&1; then
            echo "Installing pkg-config, g++, libgmp-dev, libmpfr-dev, and libboost-dev via apt-get..."
            apt_update_once "$sudo_cmd"
            $sudo_cmd apt-get -o Acquire::http::Timeout=15 -o Acquire::Retries=3 install -y --no-install-recommends \
                pkg-config g++ libgmp-dev libmpfr-dev libboost-dev
        elif command -v dnf >/dev/null 2>&1; then
            echo "Installing pkgconf-pkg-config, gcc-c++, gmp-devel, mpfr-devel, and boost-devel via dnf..."
            $sudo_cmd dnf install -y pkgconf-pkg-config gcc-c++ gmp-devel mpfr-devel boost-devel
        elif command -v yum >/dev/null 2>&1; then
            echo "Installing pkgconfig, gcc-c++, gmp-devel, mpfr-devel, and boost-devel via yum..."
            $sudo_cmd yum install -y pkgconfig gcc-c++ gmp-devel mpfr-devel boost-devel
        else
            echo "error: Unsupported Linux package manager. Please install pkg-config, g++, GMP, MPFR, and Boost dev packages manually." >&2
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

install_windows() {
    local msys_repo="clangarm64"
    local msys_arch="aarch64"
    if [ "$ARCH" = "x86_64" ]; then
        msys_repo="clang64"
        msys_arch="x86_64"
    fi
    local sleef_header="$SLEEF_HEADER"
    local sleef_path="$WIN_DEPS_INCLUDE/$sleef_header"
    local sleef_tag="3.9.0"

    local arch_stamp="$WIN_DEPS_ROOT/.arch"
    if [ ! -f "$arch_stamp" ] || [ "$(cat "$arch_stamp" 2>/dev/null || true)" != "$ARCH" ]; then
        echo "Refreshing $WIN_DEPS_ROOT for target arch: $ARCH"
        rm -rf "$WIN_DEPS_INCLUDE" "$WIN_DEPS_LIB" "$WIN_DEPS_BIN"
    fi
    mkdir -p "$WIN_DEPS_INCLUDE" "$WIN_DEPS_LIB" "$WIN_DEPS_BIN"
    printf '%s\n' "$ARCH" > "$arch_stamp"

    # Install prebuilt GMP and MPFR from MSYS2 Clang-UCRT repo (seconds vs ~25m vcpkg source build)
    if ! has_win_gmp_mpfr || [ ! -f "$WIN_DEPS_BIN/libmpfr-6.dll" ]; then
        local base_url="https://mirror.msys2.org/mingw/${msys_repo}/"
        echo "Fetching MSYS2 ${msys_repo} package index..."
        local listing
        listing="$(curl -fsSL --retry 3 "$base_url")"
        local tmp_dir
        tmp_dir="$(mktemp -d)"
        local extract_dir="$tmp_dir/extract"
        mkdir -p "$extract_dir"
        for pkg in gmp mpfr; do
            local pkg_name
            pkg_name="$(printf '%s\n' "$listing" | grep -oE "mingw-w64-clang-${msys_arch}-${pkg}-[0-9][^\"]+\\.pkg\\.tar\\.zst" | sort -V | tail -n 1)"
            if [ -z "$pkg_name" ]; then
                rm -rf "$tmp_dir"
                echo "error: Could not find prebuilt ${pkg} package in ${base_url}" >&2
                exit 1
            fi
            echo "Downloading ${pkg_name}..."
            curl -fsSL --retry 3 "${base_url}${pkg_name}" -o "$tmp_dir/$pkg_name"
            if [ -x "/c/Windows/System32/tar.exe" ]; then
                /c/Windows/System32/tar.exe -xf "$(to_native_path "$tmp_dir/$pkg_name")" -C "$(to_native_path "$extract_dir")"
            else
                tar --zstd -xf "$tmp_dir/$pkg_name" -C "$extract_dir"
            fi
        done
        cp -f "$extract_dir/$msys_repo/include/"*.h "$WIN_DEPS_INCLUDE/"
        cp -f "$extract_dir/$msys_repo/bin/"*.dll "$WIN_DEPS_BIN/"
        cp -f "$extract_dir/$msys_repo/lib/libgmp.dll.a" "$WIN_DEPS_LIB/gmp.lib"
        cp -f "$extract_dir/$msys_repo/lib/libmpfr.dll.a" "$WIN_DEPS_LIB/mpfr.lib"
        rm -rf "$tmp_dir"
        echo "✓ Installed prebuilt GMP and MPFR into $WIN_DEPS_ROOT"
    else
        echo "✓ Prebuilt GMP and MPFR already installed ($WIN_DEPS_ROOT)"
    fi

    if [ ! -f "$WIN_DEPS_INCLUDE/boost/math/special_functions.hpp" ]; then
        local base_url="https://mirror.msys2.org/mingw/${msys_repo}/"
        echo "Fetching MSYS2 ${msys_repo} Boost headers..."
        local listing
        listing="$(curl -fsSL --retry 3 "$base_url")"
        local boost_pkg
        boost_pkg="$(printf '%s\n' "$listing" | grep -oE "mingw-w64-clang-${msys_arch}-boost-[0-9][^\"]+\\.pkg\\.tar\\.zst" | sort -V | tail -n 1)"
        if [ -z "$boost_pkg" ]; then
            echo "error: Could not find prebuilt boost package in ${base_url}" >&2
            exit 1
        fi
        local tmp_dir
        tmp_dir="$(mktemp -d)"
        local extract_dir="$tmp_dir/extract"
        mkdir -p "$extract_dir"
        curl -fsSL --retry 3 "${base_url}${boost_pkg}" -o "$tmp_dir/$boost_pkg"
        if [ -x "/c/Windows/System32/tar.exe" ]; then
            /c/Windows/System32/tar.exe -xf "$(to_native_path "$tmp_dir/$boost_pkg")" -C "$(to_native_path "$extract_dir")"
        else
            tar --zstd -xf "$tmp_dir/$boost_pkg" -C "$extract_dir"
        fi
        cp -rf "$extract_dir/$msys_repo/include/boost" "$WIN_DEPS_INCLUDE/"
        rm -rf "$tmp_dir"
        echo "✓ Installed Boost headers into $WIN_DEPS_INCLUDE/boost"
    else
        echo "✓ Boost headers already installed ($WIN_DEPS_INCLUDE/boost)"
    fi

    # Build SLEEF 3.9.0 inline header
    if [ -f "$sleef_path" ]; then
        echo "✓ Header-inlined SLEEF already installed ($sleef_path)"
    else
        # Ensure CMake and Ninja are installed and on PATH
        if [ -d "/c/Program Files/CMake/bin" ]; then
            export PATH="/c/Program Files/CMake/bin:$PATH"
        fi
        if ! command -v cmake >/dev/null 2>&1; then
            echo "Installing CMake via winget..."
            winget install --id Kitware.CMake --source winget --accept-source-agreements --accept-package-agreements -e
            [ -d "/c/Program Files/CMake/bin" ] && export PATH="/c/Program Files/CMake/bin:$PATH"
        fi
        if ! command -v ninja >/dev/null 2>&1; then
            echo "Installing Ninja via winget..."
            winget install --id Ninja-build.Ninja --source winget --accept-source-agreements --accept-package-agreements -e
            for ninja_dir in "$LOCALAPPDATA/Microsoft/WinGet/Links" "$LOCALAPPDATA/Microsoft/WinGet/Packages"/Ninja-build.Ninja*; do
                [ -d "$ninja_dir" ] && export PATH="$ninja_dir:$PATH"
            done
        fi

        echo "Building and installing SLEEF ${sleef_tag} inline header ($sleef_path)..."
        SLEEF_TMP_DIR="$(mktemp -d)"
        git clone --depth 1 --branch "$sleef_tag" https://github.com/shibatch/sleef.git "$SLEEF_TMP_DIR/sleef"
        sed -i 's/aarch64|arm64/aarch64|arm64|ARM64/' "$SLEEF_TMP_DIR/sleef/Configure.cmake"
        local cmake_compiler_args=()
        if command -v clang >/dev/null 2>&1 && command -v clang++ >/dev/null 2>&1; then
            cmake_compiler_args=(-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++)
        fi
        cmake -S "$(to_native_path "$SLEEF_TMP_DIR/sleef")" -B "$(to_native_path "$SLEEF_TMP_DIR/build")" -G Ninja \
            ${cmake_compiler_args[@]+"${cmake_compiler_args[@]}"} \
            -DCMAKE_BUILD_TYPE=Release \
            -DSLEEF_BUILD_INLINE_HEADERS=ON \
            -DSLEEF_BUILD_TESTS=OFF \
            -DSLEEF_BUILD_SCALAR_LIB=OFF \
            -DSLEEF_BUILD_QUAD=OFF \
            -DSLEEF_BUILD_DFT=OFF \
            -DSLEEF_BUILD_GNUABI_LIBS=OFF \
            -DSLEEF_BUILD_SHARED_LIBS=OFF
        cmake --build "$(to_native_path "$SLEEF_TMP_DIR/build")" --target inline_headers_util
        local built_header
        built_header="$(find "$SLEEF_TMP_DIR/build" -name "$sleef_header" | head -n 1)"
        if [ -z "$built_header" ]; then
            echo "error: Failed to generate ${sleef_header} from SLEEF ${sleef_tag}" >&2
            exit 1
        fi
        cp "$built_header" "$sleef_path"
        rm -rf "$SLEEF_TMP_DIR"
        SLEEF_TMP_DIR=""
        echo "✓ Installed $sleef_path (SLEEF ${sleef_tag})"
    fi
}

case "$OS" in
    Darwin) install_macos ;;
    Linux) install_linux ;;
    MINGW*|MSYS*|CYGWIN*) install_windows ;;
    *)
        echo "error: Unsupported OS '$OS'. Install pkg-config, GMP, and MPFR manually." >&2
        exit 1
        ;;
esac

# 3. Verify toolchain & native library visibility
echo ""
echo "--- Verification Summary ---"
if command -v swift >/dev/null 2>&1; then
    echo "✓ Swift:      $(swift --version 2>&1 | head -n 1) ($ARCH)"
else
    echo "✗ Swift:      not found on PATH" >&2
    exit 1
fi

if [ "$IS_WINDOWS" -eq 0 ]; then
    if has_pkg_config_gmp_mpfr; then
        echo "✓ GMP:        $(pkg-config --modversion gmp)"
        echo "✓ MPFR:       $(pkg-config --modversion mpfr)"
    else
        echo "✗ GMP/MPFR:   GMP and GNU MPFR >= 4.2.0 via pkg-config are required" >&2
        exit 1
    fi
else
    if has_win_gmp_mpfr && [ -f "$WIN_DEPS_BIN/libmpfr-6.dll" ]; then
        mpfr_ver="$(grep -m1 'define MPFR_VERSION_STRING' "$WIN_DEPS_INCLUDE/mpfr.h" | sed -E 's/.*"([^"]+)".*/\1/' || echo "unknown")"
        echo "✓ GMP/MPFR:   MSYS2 Clang-UCRT ($ARCH) | MPFR ${mpfr_ver} ($WIN_DEPS_ROOT)"
    else
        echo "✗ GMP/MPFR:   missing in $WIN_DEPS_ROOT (run ./scripts/setup.sh)" >&2
        exit 1
    fi
    if [ -f "$WIN_DEPS_INCLUDE/$SLEEF_HEADER" ]; then
        sleef_ver="$(grep -m1 'generated by SLEEF' "$WIN_DEPS_INCLUDE/$SLEEF_HEADER" | sed -E 's/.*SLEEF //' || echo "inline")"
        echo "✓ SLEEF:      ${sleef_ver} (header-inlined $WIN_DEPS_INCLUDE/$SLEEF_HEADER)"
    else
        echo "✗ SLEEF:      $WIN_DEPS_INCLUDE/$SLEEF_HEADER not found on Windows" >&2
        exit 1
    fi
fi

if [ "$OS" = "Linux" ]; then
    sleef_header_path="/usr/local/include/$SLEEF_HEADER"
    if [ -f "$sleef_header_path" ]; then
        sleef_ver="$(grep -m1 'generated by SLEEF' "$sleef_header_path" | sed -E 's/.*SLEEF //' || echo "inline")"
        echo "✓ SLEEF:      ${sleef_ver} (header-inlined $sleef_header_path)"
    else
        echo "✗ SLEEF:      $sleef_header_path not found on Linux" >&2
        exit 1
    fi
fi

boost_header=""
if boost_header="$(find_boost_header)"; then
    echo "✓ Boost:      $boost_header"
else
    echo "✗ Boost:      boost/math/special_functions.hpp not found (run ./scripts/setup.sh)" >&2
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
