#!/usr/bin/env bash

# This file is part of RetroPie-Extra, a supplement to RetroPie.
# https://github.com/Renetrox/RetroPie-Extra
# See the LICENSE file distributed with this source.

rp_module_id="lr-melonds-rearmed"
rp_module_desc="NDS emu - melonDS-ReARMed (experimental optimized Nintendo DS core)"
rp_module_help="ROM Extensions: .nds .zip .7z\n\nCopy your Nintendo DS roms to $romdir/nds\n\nCopy firmware.bin, bios7.bin and bios9.bin to $biosdir\n\nExperimental software renderer build for 64-bit x86 and ARM. Enable Experimental SIMD Rasterizer in core options to test NEON/SSE2. General Frameskip and Independent 3D Frameskip (Experimental) are optional and disabled by default. Use the software renderer. No XINIT wrapper is required by the core. ARM64 JIT Fast Memory defaults to disabled; analog touch is configurable. Enable Decoded Texture Cache (Experimental) for A/B tests. Includes phase 8 capture prediction, 1/2/4 raster workers and automatic detection of alternating display phases. Fixed frameskip draws a whole display cycle before omitting cycles in alternating-screen games. Adaptive retains its frame limit. All core options remain available with clarified English help. Enable Frameskip Diagnostics and check display_period. Experimental 3D Frameskip preserves required capture rendering. Broader compatibility and performance validation pending."
rp_module_licence="GPL3 https://raw.githubusercontent.com/Renetrox/melonDS-ReARMed/8ac25435dcc195d11f3e237735f1e684f6386a3f/LICENSE"
rp_module_repo="git https://github.com/Renetrox/melonDS-ReARMed.git master 8ac25435dcc195d11f3e237735f1e684f6386a3f"
rp_module_section="exp"
rp_module_flags=""

function depends_lr-melonds-rearmed() {
    getDepends build-essential git pkg-config
}

function sources_lr-melonds-rearmed() {
    # Existing installations may have cloned the earlier test branch.
    if [[ -d "$md_build/.git" ]]; then
        git -C "$md_build" fetch origin "+refs/heads/master:refs/remotes/origin/master" || return 1
    fi
    gitPullOrClone || return 1
    if [[ "$(git -C "$md_build" rev-parse HEAD)" != "8ac25435dcc195d11f3e237735f1e684f6386a3f" ]]; then
        md_ret_errors+=("Unexpected melonDS-ReARMed source revision; refusing to build")
        return 1
    fi
}

function build_lr-melonds-rearmed() {
    local arch
    # The Makefile expects arm64, not the Linux uname spelling aarch64.
    case "$(gcc -dumpmachine)" in
        aarch64*) arch="arm64" ;;
        x86_64*) arch="x86_64" ;;
        *)
            md_ret_errors+=("melonDS-ReARMed requires a native 64-bit ARM or x86 toolchain")
            return 1
            ;;
    esac

    local params=(platform=unix ARCH="$arch" DISABLE_OPENGL=1 AUTO_VECTORIZE=0)
    local build_status=0

    # Limit concurrent compilation on low-memory machines.
    rpSwap on 1000
    rm -f "$md_build/melonds_rearmed_libretro.so"
    make "${params[@]}" clean || build_status=$?
    if (( build_status == 0 )); then
        make -j2 "${params[@]}" || build_status=$?
    fi
    rpSwap off
    (( build_status == 0 )) || return "$build_status"

    md_ret_require="$md_build/melonds_rearmed_libretro.so"
}

function install_lr-melonds-rearmed() {
    md_ret_files=(
        'melonds_rearmed_libretro.so'
        'LICENSE'
        'EXPERIMENTS.es.md'
        'COMPATIBILITY.es.md'
        'PHASE2-INTEGRATION.es.md'
        'DSPERATE-PHASE3.es.md'
        'PHASE4.es.md'
        'PHASE5.es.md'
        'AUDIO-PROFILE.es.md'
        'PHASE6.es.md'
        'PHASE7.es.md'
        'PHASE8.es.md'
        'DISPLAY-PHASE-AUDIT.es.md'
        'melonds_rearmed_libretro.info'
    )
}

function configure_lr-melonds-rearmed() {
    mkRomDir "nds"
    defaultRAConfig "nds"

    # Register as an alternative, without replacing the stock melonDS core
    # or changing the user's default emulator or shared core options.
    # Use the canonical libretro filename; addEmulator supplies the RetroArch command.
    addEmulator 0 "$md_id" "nds" "$md_inst/melonds_rearmed_libretro.so"
    addSystem "nds"

    # RetroArch looks up metadata by the core basename. Keep a copy in the
    # module as well, since a RetroArch core-info update may clean local files.
    local info="$configdir/all/retroarch/cores/melonds_rearmed_libretro.info"
    if [[ "${md_mode:-}" == "remove" ]]; then
        rm -f -- "$info"
    else
        install -D -m 0644 "$md_inst/melonds_rearmed_libretro.info" "$info" || return 1
    fi

    # Remove only the superseded filename from this module after a successful
    # installation. Never modify the stock lr-melonds installation or saves.
    if [[ "${md_mode:-}" == "install" && "${md_inst%/}" == */lr-melonds-rearmed &&
          -s "$md_inst/melonds_rearmed_libretro.so" ]]; then
        rm -f -- "$md_inst/melonds_libretro.so"
    fi
}
