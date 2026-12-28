#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%kklass_autoload.sh}../kbool.sh" || return
kk.unit kklass_autoload || return $__kk_unit_rc
# kklass_autoload.sh - Transparent auto-compilation mechanism for classes
#
# A unit (uses U3): kklass comes through kk.uses. KKLASS_LIB_DIR = this folder,
# lexically normalised (no fork) — the run-time copy autoloadClasses needs after
# the load (C19: KK_UNIT_DIR is only meaningful while a unit loads).
kk._kklass_libdir() { local __kk_n; kk._unit_lexnorm "$KK_UNIT_DIR"; KKLASS_LIB_DIR=$__kk_n; }
kk._kklass_libdir
unset -f kk._kklass_libdir
kk.uses kklass || return

autoloadClasses_runtime_source() {
    local source_file="$1"
    local runtime_file="$2"

    source "$KKLASS_LIB_DIR/kklass.sh"

    if [[ "$source_file" == *.kkp ]]; then
        bash "$KKLASS_LIB_DIR/kklass_kkp.sh" "$source_file" "$runtime_file" || return 1
        # a `unit X;` translation bootstraps kbool from ${KBOOL_HOME-} (§7.4 user
        # form): with neither kbool nor KBOOL_HOME, this kklass's own kbool (U2b R5)
        if [[ ${__KK_UNITS[@]@a} != A* && -z ${KBOOL_HOME-} ]]; then
            KBOOL_HOME=${KKLASS_LIB_DIR%/*}
        fi
        source "$runtime_file"
    else
        source "$source_file"
    fi
}

# Auto-load classes with transparent compilation
# Usage: autoloadClasses <source.kk|source.kkp> [--force-compile] [--no-compile]
autoloadClasses() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off autoloadClasses "$@"; return; }   # exact names (K3)
    local source_file="$1"
    local force_compile=false
    local no_compile=false
    
    # Parse options
    shift
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --force-compile|-f)
                force_compile=true
                shift
                ;;
            --no-compile|-n)
                no_compile=true
                shift
                ;;
            *)
                echo "Warning: Unknown option: $1" >&2
                shift
                ;;
        esac
    done
    
    # Validate source file
    if [[ ! -f "$source_file" ]]; then
        echo "Error: Source file not found: $source_file" >&2
        return 1
    fi
    
    # Generate compiled filename (.kk -> .ckk/filename.ckk.sh). The cache dir is
    # $(pwd)/.ckk by contract (tests 027-033, 063); KKLASS_CKK_DIR overrides it
    # so that e.g. two test runs on different bash versions do not race on the
    # same compiled file; between the two, when kbool is loaded, the config's
    # `ckkdir` (kk.config ckkdir: KBOOL_CONFIG / project / user / system, U11,
    # uses U2b).
    # `|| :`: GNU dirname/basename fail on a leading `-` (`-foo.kk`); the old
    # `local x=$(...)` ignored that, so the split form must too (not a set -e exit)
    local source_dir source_name
    source_dir="$(dirname "$source_file")" || :
    source_name="$(basename "$source_file")" || :
    local source_stem="$source_name"
    local ckk_dir="${KKLASS_CKK_DIR:-}"
    if [[ -z "$ckk_dir" ]]; then
        local __kk_al_r="${RESULT-}"
        if [[ ${__KK_LOADED[@]@a} == A ]] && declare -F kk.config >/dev/null && kk.config ckkdir 2>/dev/null; then
            ckk_dir="$RESULT"
        fi
        RESULT="$__kk_al_r"
        [[ -n "$ckk_dir" ]] || ckk_dir="$PWD/.ckk"
    fi
    [[ "$ckk_dir" == /* || "$ckk_dir" == [A-Za-z]:* ]] || ckk_dir="$PWD/$ckk_dir"
    local runtime_file=""

    case "$source_name" in
        *.kk)
            source_stem="${source_name%.kk}"
            ;;
        *.kkp)
            source_stem="${source_name%.kkp}"
            ;;
        *)
            source_stem="${source_name%.*}"
            ;;
    esac

    local compiled_file="$ckk_dir/${source_stem}.ckk.sh"
    # a .kkp's runtime translation: <stem>.sh — a `unit X;` header (U36) loads
    # only from a file named X.sh (kk.unit checks the stem, U33)
    runtime_file="$ckk_dir/${source_stem}.sh"
    
    # Create .ckk directory if it doesn't exist
    if [[ ! -d "$ckk_dir" ]]; then
        mkdir -p "$ckk_dir" 2>/dev/null || {
            echo "Warning: Could not create $ckk_dir, using source directory" >&2
            compiled_file="${source_dir}/${source_stem}.ckk.sh"
            # (never <stem>.sh next to the source: it could overwrite a real file;
            # a .kkp unit then fails its header loudly, U33)
            runtime_file="${source_dir}/${source_stem}.runtime.sh"
        }
    fi
    
    # Decision logic
    local needs_compilation=false
    
    if [[ "$force_compile" == true ]]; then
        needs_compilation=true
        echo "[autoload] Force compilation requested" >&2
    elif [[ "$no_compile" == true ]]; then
        needs_compilation=false
        if [[ ! -f "$compiled_file" ]]; then
            echo "[autoload] No compiled file found, using runtime mode" >&2
            autoloadClasses_runtime_source "$source_file" "$runtime_file"
            return "$?"
        fi
        # a cache of another format (round 5 / P15 review F6) would load no
        # class: --no-compile does not rebuild it, so the source runs instead
        if kk._ckk_file_format "$compiled_file" && [[ $REPLY != "$__KK_CKK_FORMAT" ]]; then
            echo "[autoload] cache format $REPLY is not this kklass's ($__KK_CKK_FORMAT) and --no-compile keeps it, using runtime mode" >&2
            autoloadClasses_runtime_source "$source_file" "$runtime_file"
            return "$?"
        fi
    elif [[ ! -f "$compiled_file" ]]; then
        needs_compilation=true
        echo "[autoload] Compiled file not found: $compiled_file" >&2
    else
        # Compare modification times
        # `|| :`: no stat at all is the empty-mtime branch below, not a set -e exit
        local source_mtime compiled_mtime
        source_mtime=$(stat -c %Y "$source_file" 2>/dev/null || stat -f %m "$source_file" 2>/dev/null) || :
        compiled_mtime=$(stat -c %Y "$compiled_file" 2>/dev/null || stat -f %m "$compiled_file" 2>/dev/null) || :
        
        if [[ -z "$source_mtime" || -z "$compiled_mtime" ]]; then
            # Fallback: use ls -l and date parsing (Windows compatibility)
            needs_compilation=true
            echo "[autoload] Cannot compare timestamps, recompiling" >&2
        elif [[ "$source_mtime" -gt "$compiled_mtime" ]]; then
            needs_compilation=true
            echo "[autoload] Source file is newer, recompiling" >&2
        elif [[ "$KKLASS_LIB_DIR/kklass_compiler.sh" -nt "$compiled_file" \
                || "$KKLASS_LIB_DIR/kklass.sh" -nt "$compiled_file" \
                || ( "$source_file" == *.kkp && "$KKLASS_LIB_DIR/kklass_kkp.sh" -nt "$compiled_file" ) ]]; then
            # A cache is a verbatim dump of what the runtime built, so one made
            # by an older compiler or runtime is stale too (round 4 / P12, C15,
            # DR12: caches from before the kv fix redefined all ten kkore kv.*
            # functions when sourced). `-nt` is a stat, no fork.
            needs_compilation=true
            echo "[autoload] kklass compiler/runtime is newer than the cache, recompiling" >&2
        elif kk._ckk_file_format "$compiled_file" && [[ $REPLY != "$__KK_CKK_FORMAT" ]]; then
            # The mtimes cannot tell a cache older than this kklass when the
            # files were copied with their times kept (round 5 / P15, DR16a):
            # the cache FORMAT it names can (header read, no fork).
            needs_compilation=true
            echo "[autoload] cache format $REPLY is not this kklass's ($__KK_CKK_FORMAT), recompiling" >&2
        else
            needs_compilation=false
        fi
    fi
    
    # Compile if needed
    if [[ "$needs_compilation" == true ]]; then
        echo "[autoload] Compiling: $source_file -> $compiled_file" >&2
        
        # Run compiler
        bash "$KKLASS_LIB_DIR/kklass_compiler.sh" "$source_file" "$compiled_file" >&2
        
        if [[ $? -ne 0 ]]; then
            echo "[autoload] Compilation failed! Falling back to runtime mode" >&2
            autoloadClasses_runtime_source "$source_file" "$runtime_file"
            return "$?"
        fi
        
        echo "[autoload] Compilation successful" >&2
    else
        echo "[autoload] Using cached compiled file: $compiled_file" >&2
    fi
    
    # Load compiled file. The cache registers its classes (uses U2b): their
    # declaration sites name the file this load stands for — the source, or a
    # .kkp's runtime translation — so a cached and a runtime load of one source
    # are the same place (kk._ckk_begin reads __kk_ckk_from).
    local __kk_ckk_from="$source_file"
    [[ "$source_file" != *.kkp ]] || __kk_ckk_from="$runtime_file"
    [[ "$__kk_ckk_from" == /* || "$__kk_ckk_from" == [A-Za-z]:* ]] || __kk_ckk_from="$PWD/$__kk_ckk_from"
    source "$compiled_file"
    
    # Set flag to indicate compiled mode is active
    export KKLASS_COMPILED_MODE=1
    export KKLASS_COMPILED_FILE="$compiled_file"
    
    return 0
}

# Quick wrapper for common use case
# Usage: kkload <file.kk>
kkload() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kkload "$@"; return; }   # exact names (K3)
    autoloadClasses "$@"
}

# Force recompilation
# Usage: kkrecompile <file.kk>
kkrecompile() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kkrecompile "$@"; return; }   # exact names (K3)
    autoloadClasses "$1" --force-compile
}

# Show information about loaded classes
kkinfo() {
    if [[ -n "$KKLASS_COMPILED_MODE" ]]; then
        echo "Mode: Compiled"
        echo "File: $KKLASS_COMPILED_FILE"
        
        # Extract class list from compiled file
        local classes
        classes=$(grep "^# Compiled classes:" "$KKLASS_COMPILED_FILE" | sed 's/^# Compiled classes: //') || :
        echo "Classes: $classes"
    else
        echo "Mode: Runtime (no compiled classes loaded)"
    fi
}

# Nothing is exported (round 5 / P13, DR15 — these five functions were exported
# unconditionally since the first commit, without the kklass they call): a
# child shell loads kbool itself (`source kbool.sh; kk.uses kklass_autoload`).
