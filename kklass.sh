#!/usr/bin/env bash
[[ ${__KK_UNITS[@]@a} == A* ]] || source "${BASH_SOURCE%kklass.sh}../kbool.sh" || return
kk.unit kklass || return $__kk_unit_rc
# kklass.sh - Working class system for bash with dot notation
#
# A unit (uses U3, kklass/USES_PLAN.md §7.4): the two lines above load kbool.sh
# when it is not loaded yet and register the unit, so a direct
# `source kklass/kklass.sh` and `kk.uses kklass` load it once. The kkore system
# units it needs (klib, kerr, kvar) are always loaded by kbool.sh (U1); the
# declarative DSL (kklass_decl) is loaded at the end through kk.uses.
# KKLASS_DIR = this folder, lexically normalised (no fork): kk._taken_init
# names the framework files with it at run time (C19).
kk._kklass_dir() { local __kk_n; kk._unit_lexnorm "$KK_UNIT_DIR"; KKLASS_DIR=$__kk_n; }
kk._kklass_dir
unset -f kk._kklass_dir
# The method-body function namespaces (perf round K1, kk._body_fn):
# __kkm.OWNER.METHOD and __kkc.CLASS are kklass's, declared like kkore's own
# (kbool.sh) — taken (no class or instance of that name, see "Taken names")
# and owned in kkore's registry (kcl's census: every function prefix in the
# shell has an owner). `|| :`: a unit may be sourced under set -e.
kk._ns_declare __kkm kklass "$KKLASS_DIR/kklass.sh" || :
kk._ns_declare __kkc kklass "$KKLASS_DIR/kklass.sh" || :

# ---------------------------------------------------------------------------
# Class declaration sites — "Duplicate identifier" (uses phase U2a; design:
# kklass/USES_PLAN.md U18', U20, U21, U23, C6, C14, P4).
#
# The SITE of a class declaration (declareClass, and so every builder: the
# Pascal `class`, defineClass, defineSerializableClass, a raw
# kk._build_class_runtime) is the chain of FILE:LINE call positions from the
# innermost one outside the kklass framework files outward, up to and including
# the position inside the first sourced file (its `source` frame) — or inside
# the script itself at the bottom. A re-source of a file and a loop give the
# same chain; two calls through a wrapper (`mk A x; mk A y`) do not. Positions
# with no file behind them — a prompt, `bash -c`, a script read from stdin
# (`bash < f`, `bash -s`, a pipe), and functions defined there (bash 5.2 names
# their file `environment` / `main`, 5.3 names it `$0`) — are the one pseudo
# file "(no file)": judged by their line like any file. Leading positions inside
# such functions are skipped like kklass's own frames, so both bashes give the
# same site. A sourced `<( )` that is a FIFO (TMPDIR/sh-np.* or sh-np-*, a new
# name each time: FreeBSD's pkg bash) is the pseudo file "(process
# substitution)", so it is one site per line as /dev/fd/N is elsewhere
# (launch L3.5-7).
#
# A class that is BUILT has a site (_KKLASS_CLASS_SITE). Declaring it again:
#   * from another site          -> "kklass: Duplicate identifier: ..." naming
#     both sites, rc 1; the class is poisoned (${X}_decl_refused), the unit
#     being loaded is marked incomplete (kk._unit_taint, U34) and the rest of
#     that declaration block is swallowed silently (the sink, kklass_decl.sh):
#     an imposter unit can neither rebuild the original nor leave its Pascal
#     bodies behind;
#   * from the same site (a file without a unit header sourced again, a loop,
#     two declarations on one line) -> one `kklass: WARNING:` (kk.warn) and the
#     class is NOT rebuilt: instances, defineMethod changes and static values
#     survive; the block is swallowed, a Pascal `build` restores the static
#     methods the re-run redefined and drops its body functions; defineClass is
#     ignored as a whole. (File-scope defineMethod / addSerializable calls of
#     such a file still run: U20 covers declarations only.)
#   * at an interactive prompt (`$-` has i) from a chain with no file position
#     -> allowed: the class is rebuilt (C14). A file sourced at a prompt is
#     still checked.
# The FILE parts of two chains: the same spelling is the same file unless both
# absolute forms exist and are not `-ef` (a relative script started before a
# `cd` keeps its spelling); different spellings are compared with `[[ -ef ]]`,
# so C:/x, C:\x, /c/x, /C/X and a `..` spelling of one file are one site
# (U18'). A relative BASH_SOURCE is made absolute with $PWD when captured;
# paths are normalised lexically for the messages only.
#
# Tables (keys: class names, validated identifiers):
#   _KKLASS_CLASS_SITE[X]    the site X was built from: RAW positions, $'\x1d',
#                            the same positions with absolute files
#   _KKLASS_CLASS_SOURCE[X]  the innermost file of that site — also the set of
#                            built classes (defineMethod walks it)
#   _KKLASS_DECL_SITE[X]     the site of X's declaration still being built
#                            (declareClass -> endImplementation)
#   _KKLASS_SINK_AT[X]       "BOT|FILE": the `source` frame that opened X's sink
#   _KKLASS_TAKEN[N]         verb | class | ns: names no class / instance may take
#   _KKLASS_NS_OWNER[X]      "UNIT<US>FILE" that declared the namespace X
#   _KKLASS_LAZY[X]          X is a lazy class not loaded yet: its state (see
#                            "Lazy classes")
#   _KKLASS_LAZY_DONE[X]     1: the lazy class X is loaded
#   _KKLASS_SINK_NS[X]       `declare -f` text of the namespace X's functions a
#                            swallowed verb named (sink mode n), restored at its close
#   _KKLASS_GEN              (a scalar, not a table: never reset) the class-
#                            definition generation, kk._class_gen
#   __KKLASS_TABLES          ([on]=1) OWNERSHIP: the tables are this shell's.
# A child bash never inherits assoc arrays (functions a user exports with set -a
# or export -f do arrive): every entry point checks
# `${__KKLASS_TABLES[@]@a} == A` before it subscripts a table and starts an empty
# registry otherwise (U28) — a non-assoc table would evaluate the key as
# arithmetic (uses R14). The sink state (__KK_SINK, __KK_SINK_OPEN,
# __KK_SINK_FNS) and kklass_decl.sh's snapshot table are reset with them.
#
# Units (P4): when kbool.sh is loaded (`${__KK_LOADED[@]@a} == A`), a class
# built while a unit loads is filed with kk._unit_add_class under
# kk._unit_current; `kk.unit --forget NAME` calls kk._unit_forget_class for each,
# so the next source of the unit rebuilds them. Without kbool the site rules
# hold and the unit hooks are skipped. `kk.class --forget X` does the same for
# one class (a header-less file).
kk._class_tables() {
    unset _KKLASS_CLASS_SITE _KKLASS_CLASS_SOURCE _KKLASS_DECL_SITE _KKLASS_SINK_AT _KKLASS_CLASS_CKK \
          __KKLASS_TABLES __kk_decl_snap_taken _KKLASS_TAKEN _KKLASS_NS_OWNER _KKLASS_SINK_NS _KKLASS_LAZY \
          _KKLASS_LAZY_DONE
    declare -gA _KKLASS_CLASS_SITE=() _KKLASS_CLASS_SOURCE=() _KKLASS_DECL_SITE=() _KKLASS_SINK_AT=()
    declare -gA _KKLASS_LAZY=() _KKLASS_LAZY_DONE=()   # lazy classes ("Lazy classes" below)
    declare -gA _KKLASS_CLASS_CKK=()      # class -> 1: built from a compiled cache (uses U3 R1)
    declare -gA __kk_decl_snap_taken=()   # kklass_decl.sh: redefinition snapshots, keyed by class
    # the taken names (uses U2b, "Taken names" below): verbs, classes, declared
    # namespaces and their owners; snapshots of a refused namespace declaration
    declare -gA _KKLASS_TAKEN=() _KKLASS_NS_OWNER=() _KKLASS_SINK_NS=()
    declare -gA __KKLASS_TABLES=([on]=1)
    declare -g __KK_SINK="" __KK_SINK_OPEN="" __KK_SINK_FNS="" __KK_SINK_LAST=""
    kk._taken_init
}

# ---------------------------------------------------------------------------
# Taken names (uses phase U2b; USES_PLAN.md U22 as amended by U40, U35).
#
# A class X creates the functions X.* and the variables X_*, and so does an
# instance X. A name that is already a kklass DSL VERB, a CLASS or a declared
# function NAMESPACE (the X of functions X.* a library defines: kkore's kk kl ke
# kv kc, kklass's kkp, a unit's own name, a `kk.namespace X`) must not be taken
# again: `defineClass kv` replaced kv.new, `T.new kc` replaced kc.delete, a
# Pascal `class ke; proc enableErrorReport` deleted kkore's function (n1b).
#
# _KKLASS_TAKEN[NAME] = verb | class | ns — ONE assoc lookup on every path, no
# listing of bash's function table anywhere (U40: a listing costs O(functions)
# after any definition, measured ~quadratic: 16k functions ~0.9 s):
#   verb   every public dotless function of kklass.sh, kklass_decl.sh,
#          kklass_pascal.sh, kklass_serializable.sh, plus `uses` (U35, U32);
#   class  added when a class is registered (built, also from a .ckk cache);
#   ns     the namespaces DECLARED to kkore (kuse.sh "Declared namespaces":
#          every unit's name, kk.namespace X, the kkore namespaces of
#          kbool.sh — imported when the tables are created, then pushed by
#          kkore's hook call kk._namespace_add), plus the namespaces kklass
#          loads itself (kk kl ke kv from kkore, kkp) so they are taken also
#          when kbool is not loaded. _KKLASS_NS_OWNER[X] = "UNIT<US>FILE".
#  * A CLASS declaration (declareClass — so every builder —, a raw
#    kk._build_class_runtime, a .ckk load) of a class not built yet: a verb is
#    refused; a namespace is refused unless the declaration comes from its
#    owner (a position of the declaration's site is the owner's file: kcl's
#    dateutils unit declares `class dateutils`). (An UNdeclared prefix is not
#    taken: `kk.register_static_methods X X ...` turns it into a class.) "kklass: Duplicate identifier: 'X' is ...", rc 1; the
#    class is poisoned and the rest of its block swallowed (kklass_decl.sh, the
#    sink; mode n for a namespace: every namespace function a swallowed verb
#    names is snapshotted and restored when the sink closes).
#  * An INSTANCE name (CLASS.new NAME) that is a verb, a class or a namespace:
#    "Invalid instance name: NAME (...)", rc 1, nothing created.
#  * The other direction (U22: a unit loaded AFTER a class of that name): kkore
#    asks kk._name_in_use before it declares a namespace — kk.unit NAME and
#    kk.namespace X refuse (rc 2) a built class or a live instance.
# GAP (U40, documented): a plain library that has no unit header and never calls
# `kk.namespace` declares nothing, so its functions are not protected.

# kk._taken_init — _KKLASS_TAKEN / _KKLASS_NS_OWNER = the verbs, kklass's own
# namespaces and every namespace kkore declared so far (the caller owns the
# tables). The lists are literal (a child that inherited the functions gets no
# arrays); test 140 recomputes the verbs from the live function table.
kk._taken_init() {
    local __kk_v __kk_d=${KKLASS_DIR-}
    _KKLASS_TAKEN=()
    _KKLASS_NS_OWNER=()
    for __kk_v in \
        declareClass privateSection protectedSection publicSection classVar field property \
        constructor virtual override abstract nofields procedure declareProcedure func declareFunction \
        classProcedure classFunction endClass finalizeClass implement implementConstructor \
        endImplementation finalizeImplementation \
        class end public private protected static var proc destructor build uses \
        defineClass defineMethod defineProcedure defineFunction \
        defineSerializableClass addSerializable saveObjects loadObjects; do
        _KKLASS_TAKEN[$__kk_v]=verb
    done
    kk._namespace_add kk kklass "$__kk_d/kklass.sh"
    kk._namespace_add kkp kklass "$__kk_d/kklass_kkp.sh"
    kk._namespace_add __kkm kklass "$__kk_d/kklass.sh"     # body functions (K1)
    kk._namespace_add __kkc kklass "$__kk_d/kklass.sh"
    kk._namespace_add kl klib "${__kk_d%/*}/kkore/klib.sh"
    kk._namespace_add ke kerr "${__kk_d%/*}/kkore/kerr.sh"
    kk._namespace_add kv kvar "${__kk_d%/*}/kkore/kvar.sh"
    if [[ ${__KK_LOADED[@]@a} == A && ${__KK_NAMESPACES[@]@a} == A* ]]; then
        for __kk_v in "${!__KK_NAMESPACES[@]}"; do
            kk._namespace_add "$__kk_v" "${__KK_NAMESPACES[$__kk_v]%%$'\x1f'*}" "${__KK_NAMESPACES[$__kk_v]#*$'\x1f'}"
        done
    fi
    return 0
}

# kk._namespace_add X UNIT FILE — X is a declared namespace (kkore's hook call,
# kuse.sh kk._ns_declare). A class or a verb of that name stays what it is; a
# namespace keeps its first owner. rc 2 for an X that is not an identifier.
kk._namespace_add() {
    kk._is_ident "${1-}" || return 2
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    [[ -z ${_KKLASS_TAKEN[$1]+x} ]] || return 0
    _KKLASS_TAKEN[$1]=ns
    _KKLASS_NS_OWNER[$1]="${2-}"$'\x1f'"${3-}"
    return 0
}

# kk._name_in_use X FILE — kkore's hook before it declares the namespace X from
# FILE (kk.unit, kk.namespace): rc 0 when X is a live instance or a built class
# not declared from FILE (RESULT = "an instance of CLASS" / "a class declared at
# SITE"); rc 1 otherwise.
kk._name_in_use() {
    RESULT=""
    kk._is_ident "${1-}" || return 1
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    local __kk_p __kk_site_txt __kk_inst_cls
    local -a __kk_a
    if kk._live_instance "$1"; then
        RESULT="an instance of $__kk_inst_cls"
        return 0
    fi
    [[ -n ${_KKLASS_CLASS_SITE[$1]+x} ]] || return 1
    IFS=$'\x1f' read -r -a __kk_a <<<"${_KKLASS_CLASS_SITE[$1]#*$'\x1d'}"
    for __kk_p in "${__kk_a[@]}"; do
        __kk_p=${__kk_p%:*}
        if [[ -n $__kk_p && -n ${2-} ]] && [[ $__kk_p == "$2" || $__kk_p -ef $2 ]]; then return 1; fi
    done
    kk._class_site_text "${_KKLASS_CLASS_SITE[$1]}"
    RESULT="a class declared at $__kk_site_txt"
    return 0
}

# kk._live_instance X — rc 0 when X is a live instance (round 5 / P13, finding
# K4, decision DR14): X_class names a REGISTERED class AND X_data is an
# associative array (what CLASS.new creates and X.delete unsets) — a user's
# plain X_class variable (`css_class=btn`) is not one (before P13 `X_class`
# alone made kk.unit / kk.namespace css refuse "an instance of btn").
# __kk_inst_cls = its class (the caller's local). The caller owns the tables
# (R14) and validated X; the class name is validated before it subscripts one.
# One nameref: an indirect `${!v@a}` is empty for a declared, still empty
# assoc (`declare -gA X_data`, an instance without properties).
kk._live_instance() {
    # R14 (review F2): CLASS.new never makes X_class or X_data a nameref — a
    # nameref is not followed (its target may be `arr[$(cmd)]`: expanding it
    # would run cmd on every class declaration / kk.unit / kk.namespace)
    [[ -R ${1}_class || -R ${1}_data ]] && return 1
    local __kk_v=${1}_class
    [[ -n ${!__kk_v+x} ]] || return 1
    __kk_inst_cls=${!__kk_v}
    kk._is_ident "$__kk_inst_cls" && [[ -n ${_KKLASS_CLASS_SITE[$__kk_inst_cls]+x} ]] || return 1
    local -n __kk_li_d=${1}_data
    [[ ${__kk_li_d@a} == *A* ]]
}

# kk._ns_txt X -> __kk_ns_txt: "X.* of unit U (FILE)" / "X.* (FILE)" for messages.
kk._ns_txt() {
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables     # ownership first (R14)
    __kk_ns_txt="${1-}.*"
    kk._is_ident "${1-}" || return 0
    local __kk_o=${_KKLASS_NS_OWNER[$1]-} __kk_u __kk_f __kk_site_txt
    __kk_u=${__kk_o%%$'\x1f'*}
    __kk_f=${__kk_o#*$'\x1f'}
    __kk_ns_txt="$1.*"
    [[ -z $__kk_u ]] || __kk_ns_txt+=" of unit $__kk_u"
    if [[ -n $__kk_f ]]; then
        kk._class_site_text $'\x1d'"$__kk_f:0"
        __kk_ns_txt+=" (${__kk_site_txt%:0})"
    fi
}

# kk._taken_check CLASS — may a class CLASS that is not built yet be declared?
# rc 0 yes; rc 1 CLASS is a DSL verb, a declared namespace it does not own or a live instance (K4):
# printed (the caller's __kk_site names the refused declaration), the loading
# unit marked incomplete (U34); __kk_taken_kind = verb | ns | instance for the caller.
kk._taken_check() {
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables     # ownership first (R14)
    kk._is_ident "${1-}" || return 0
    local __kk_site_txt __kk_ns_txt __kk_what __kk_f __kk_p
    local -a __kk_ra __kk_aa
    __kk_taken_kind=""
    case ${_KKLASS_TAKEN[$1]-} in
        verb)
            __kk_taken_kind=verb
            __kk_what="a kklass DSL verb"
            ;;
        ns)
            # its owner may declare it as a class (a unit `dateutils` -> class dateutils)
            __kk_f=${_KKLASS_NS_OWNER[$1]-}
            __kk_f=${__kk_f#*$'\x1f'}
            if [[ -n $__kk_f ]]; then
                IFS=$'\x1f' read -r -a __kk_ra <<<"${__kk_site%%$'\x1d'*}"
                IFS=$'\x1f' read -r -a __kk_aa <<<"${__kk_site#*$'\x1d'}"
                for __kk_p in "${__kk_ra[@]}" "${__kk_aa[@]}"; do
                    __kk_p=${__kk_p%:*}
                    [[ -n $__kk_p ]] || continue
                    if [[ $__kk_p == "$__kk_f" || $__kk_p -ef $__kk_f ]]; then return 0; fi
                done
            fi
            __kk_taken_kind=ns
            kk._ns_txt "$1"
            __kk_what="a function namespace ($__kk_ns_txt)"
            ;;
        *)  # a live instance (round 5 / P13, K4, DR14): its X.* functions and
            # X_* variables are the instance's — refused like a namespace (the
            # sink, mode n, keeps the instance functions a swallowed verb names)
            local __kk_inst_cls
            kk._live_instance "$1" || return 0
            __kk_taken_kind=instance
            __kk_what="a live instance of class $__kk_inst_cls"
            ;;
    esac
    kk._class_site_text "$__kk_site"
    echo "kklass: Duplicate identifier: '$1' is $__kk_what; refusing to declare a class '$1' at ${__kk_site_txt}" >&2
    if [[ ${__KK_LOADED[@]@a} == A ]]; then kk._unit_taint 1; fi
    return 1
}

# kk._new_refused NAME — the message of a .new refused by _KKLASS_TAKEN.
kk._new_refused() {
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables     # ownership first (R14)
    local __kk_ns_txt __kk_w
    case ${_KKLASS_TAKEN[${1:-.}]-} in
        verb)  __kk_w="a kklass DSL verb" ;;
        class) __kk_w="the name of a class" ;;
        ns)    kk._ns_txt "$1"; __kk_w="a function namespace: $__kk_ns_txt" ;;
        *)     __kk_w="a taken name" ;;
    esac
    echo "Invalid instance name: ${1-} ($__kk_w)" >&2
    return 1
}

[[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables

# kk._class_site — the site of the class verb being run (see above), into the
# CALLER's __kk_site (RAW positions FILE:LINE joined by $'\x1f', innermost
# first, then $'\x1d' and the same positions with absolute FILEs; a pseudo file
# is ''), __kk_site_tty (1 = an interactive shell and no position in a file)
# and __kk_site_open ("BOT|FILE" of the first `source` frame — BOT counted from
# the bottom of the stack — or "-1|"). Fork-free.
kk._class_site() {
    local __i __n=${#BASH_SOURCE[@]} __f __a __started=0 __nofile=1 __script=0 __raw="" __abs="" __l __z=""
    [[ ${FUNCNAME[__n-1]-} == main ]] && __script=1
    # Outside a script (no bottom `main` frame) 5.3 names the file of a function
    # defined at a prompt / in bash -c / on stdin after $0 — a pseudo file,
    # unless $0 is a real file other than bash itself (`bash -c 'source "$0"'
    # f.sh`, the ktests runner). Decided once per value of $0.
    if (( ! __script )) && [[ -n $0 ]]; then
        if [[ ${__KK_SITE_Z0-} != "$0" ]]; then
            __KK_SITE_Z0=$0 __KK_SITE_Z0P=1
            if [[ -f $0 ]] && ! [[ -n ${BASH-} && $0 -ef $BASH ]]; then __KK_SITE_Z0P=0; fi
        fi
        [[ $__KK_SITE_Z0P == 1 ]] && __z=$0
    fi
    __kk_site_open="-1|"
    for (( __i = 0; __i < __n; __i++ )); do
        # the bottom `main` frame of a script has no call position of its own
        (( __script && __i == __n - 1 )) && break
        __f=${BASH_SOURCE[__i+1]-}
        # a pseudo file: a function defined at a prompt, in bash -c or in a
        # script read from stdin (5.2: environment / main; 5.3: $0), or one
        # inherited from the environment
        if [[ $__f == environment || $__f == main || ( -n $__z && $__f == "$__z" ) ]]; then
            (( __started )) || continue
            __f=""
        elif (( ! __started )); then
            case ${__f##*/} in
                kklass.sh|kklass_decl.sh|kklass_pascal.sh|kklass_kkp.sh|kklass_serializable.sh|kklass_autoload.sh|kklass_compiler.sh) continue ;;
            esac
            # a load image kkore sourced (kk.image): after an image start
            # kklass's functions are defined by it — skipped as kklass's own
            # files are (a site with its positions would be no file's)
            if [[ -n $__f && ${__KK_IMG_LOADED[@]@a} == A && -n ${__KK_IMG_LOADED[$__f]+x} ]]; then continue; fi
        fi
        __started=1
        # `source <( )` where the substitution is a FIFO (FreeBSD's pkg bash:
        # TMPDIR/sh-np.XXXXXX, sh-np-N where bash has no mktemp(3); a NEW
        # name each time and already unlinked while it is sourced — launch
        # L3.5-7): the pseudo file "(process substitution)", judged by its
        # line, as /dev/fd/N is where `<( )` is /dev/fd (two substitutions on
        # one site are the same site there too). A regular file of that name
        # that exists is a file.
        if [[ ${__f##*/} == sh-np[.-]* ]] && { [[ ! -e $__f ]] || [[ -p $__f ]]; }; then
            __f='(process substitution)'
        fi
        case $__f in
            '') __a="" ;;
            '(process substitution)') __a=$__f; __nofile=0 ;;
            /*|[A-Za-z]:[/\\]*) __a=$__f; __nofile=0 ;;
            *) __a=$PWD/$__f; __nofile=0 ;;
        esac
        __l=${BASH_LINENO[__i]-0}
        __raw+="${__raw:+$'\x1f'}$__f:$__l"
        __abs+="${__abs:+$'\x1f'}$__a:$__l"
        if [[ ${FUNCNAME[__i+1]-} == source ]]; then
            __kk_site_open="$(( __n - 2 - __i ))|${BASH_SOURCE[__i+1]}"
            break
        fi
    done
    __kk_site=$__raw$'\x1d'$__abs
    __kk_site_tty=0
    if (( __nofile )) && [[ $- == *i* ]]; then __kk_site_tty=1; fi
    return 0
}

# kk._class_site_same SITE_A SITE_B — rc 0 when both are the same site: the
# same lines and, per position, the same file (see "The FILE parts" above).
kk._class_site_same() {
    [[ $1 == "$2" ]] && return 0
    local -a __ra __rb __aa __ab
    local __k __fa __fb
    IFS=$'\x1f' read -r -a __ra <<<"${1%%$'\x1d'*}"
    IFS=$'\x1f' read -r -a __rb <<<"${2%%$'\x1d'*}"
    IFS=$'\x1f' read -r -a __aa <<<"${1#*$'\x1d'}"
    IFS=$'\x1f' read -r -a __ab <<<"${2#*$'\x1d'}"
    (( ${#__ra[@]} == ${#__rb[@]} && ${#__aa[@]} == ${#__ra[@]} && ${#__ab[@]} == ${#__rb[@]} )) || return 1
    for (( __k = 0; __k < ${#__ra[@]}; __k++ )); do
        [[ ${__ra[__k]##*:} == "${__rb[__k]##*:}" ]] || return 1
        __fa=${__aa[__k]%:*} __fb=${__ab[__k]%:*}
        [[ $__fa == "$__fb" ]] && continue
        if [[ ${__ra[__k]%:*} == "${__rb[__k]%:*}" ]]; then
            # one spelling: the same file unless both absolute forms are files and differ
            if [[ -e $__fa && -e $__fb ]] && ! [[ $__fa -ef $__fb ]]; then return 1; fi
            continue
        fi
        [[ -n $__fa && -n $__fb && $__fa -ef $__fb ]] || return 1
    done
    return 0
}

# kk._class_site_text SITE -> __kk_site_txt: "FILE:LINE <- FILE:LINE ..." from
# the absolute positions, each FILE normalised lexically (`\` -> `/`, `.`, `..`
# and `//` folded), a pseudo file as "(no file)" — for messages only. A path
# is split by word splitting under set -f (the core read audit, K4: an
# `IFS=/ read -a <<<` kept the here-string's LF in a last part ending in a
# lone UTF-8 lead byte on bash 5.1/5.2).
kk._class_site_text() {
    local -
    set -f
    local -a __a __s __o
    local __p __f __pre __g __t="" IFS=/
    IFS=$'\x1f' read -r -a __a <<<"${1#*$'\x1d'}"
    for __p in "${__a[@]}"; do
        __f=${__p%:*} __f=${__f//\\//} __pre=""
        case $__f in
            '') __f="(no file)" ;;
            '(process substitution)') ;;
            *)
                [[ $__f == [A-Za-z]:/* ]] && { __pre=${__f:0:2}; __f=${__f:2}; }
                __o=()
                __s=($__f)
                for __g in "${__s[@]}"; do
                    case $__g in
                        ''|.) ;;
                        ..) (( ${#__o[@]} )) && unset '__o[${#__o[@]}-1]' ;;
                        *) __o+=("$__g") ;;
                    esac
                done
                __f="$__pre/${__o[*]}"
                ;;
        esac
        __t+="${__t:+ <- }$__f:${__p##*:}"
    done
    __kk_site_txt=$__t
}

# kk._class_verdict CLASS [SITE] — may CLASS be built from the current site
# (or from SITE: a compiled cache names the site its class was built from)?
#   rc 0 yes (not built yet, or a prompt redefinition), __kk_site = the site;
#   rc 1 "Duplicate identifier" (printed; the loading unit tainted, U34);
#   rc 2 the same site again (WARNING printed);
#   rc 3 not built yet, but CLASS is a DSL verb or a function namespace
#        (printed, "Taken names" above; __kk_taken_kind = verb | ns | instance).
# Needs the caller's locals __kk_site __kk_site_tty __kk_site_open
# __kk_taken_kind.
kk._class_verdict() {
    local __kk_c=$1 __kk_site_txt __kk_old
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    if (( $# > 1 )); then
        __kk_site=$2 __kk_site_tty=0 __kk_site_open="-1|"
    else
        kk._class_site
    fi
    if [[ -z ${_KKLASS_CLASS_SITE[$__kk_c]+x} ]]; then
        kk._taken_check "$__kk_c" || return 3
        return 0
    fi
    (( __kk_site_tty )) && return 0
    kk._class_site_text "${_KKLASS_CLASS_SITE[$__kk_c]}"; __kk_old=$__kk_site_txt
    if kk._class_site_same "${_KKLASS_CLASS_SITE[$__kk_c]}" "$__kk_site"; then
        # built from a cache of this very place (U3 R1): the source's own
        # declaration is skipped silently, once
        if (( $# == 1 )) && [[ -n ${_KKLASS_CLASS_CKK[$__kk_c]+x} ]]; then
            unset '_KKLASS_CLASS_CKK[$__kk_c]'
            return 2
        fi
        kk.warn "kklass: WARNING: class '${__kk_c}' declared again from the same place (${__kk_old}); ignored, the class is not rebuilt"
        return 2
    fi
    kk._class_site_text "$__kk_site"
    echo "kklass: Duplicate identifier: class '${__kk_c}' is already declared at ${__kk_old}; refusing to redeclare it at ${__kk_site_txt}" >&2
    # a structural error inside a unit's load: that unit is not complete (U34)
    if [[ ${__KK_LOADED[@]@a} == A ]]; then kk._unit_taint 1; fi
    return 1
}

# kk._class_gen — the class-definition generation _KKLASS_GEN (a count) + 1:
# every change of class structure bumps it — a class built or rebuilt
# (kk._class_register: defineClass, the declarative DSL, a compiled cache) and
# a method defined into a built class (_defineMethodType), a class forgotten
# (kk._unit_forget_class). kkore's chained load images
# (kklass/docs/dev/archive/IMAGE_PLAN.md §7.7, I2b fix rounds F3, G5) read it: a load
# that builds or changes a class makes it a base slot of its image, so a start
# in a script that changed a class after the prior set is a plain kk.uses
# (R13). A value that is not a count (an environment preset) starts again at
# 1 — no arithmetic on it. Fork-free; written global even under a caller's
# local, but READ through bash's dynamic scope like any variable (the image
# base check too): a calling function's local named _KKLASS_GEN shadows it.
kk._class_gen() {
    if [[ ${_KKLASS_GEN-} == [0-9]* && $_KKLASS_GEN != *[!0-9]* && ${#_KKLASS_GEN} -lt 18 ]]; then
        declare -g _KKLASS_GEN=$(( 10#$_KKLASS_GEN + 1 ))
    else
        declare -g _KKLASS_GEN=1
    fi
}
# (defined when kklass loads, so a class build only changes it — never a new
# variable after a load, which a unit's stray-variable contract would flag:
# kcl/fv.views 001, CI 45582936380; a value already there is kept — a
# re-source, an environment preset; I2b fix round 2)
[[ -n ${_KKLASS_GEN+x} ]] || declare -g _KKLASS_GEN=0

# kk._class_register CLASS SITE [UNIT] — CLASS is built: remember its site, file
# it under UNIT (a compiled cache's source unit, uses U3) or else the unit being
# loaded (P4). rc 2 for a CLASS that is not an identifier.
kk._class_register() {
    [[ -n ${1-} ]] && kk._is_ident "$1" || return 2
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    local __kk_f=${2#*$'\x1d'} __kk_r
    __kk_f=${__kk_f%%$'\x1f'*}
    __kk_f=${__kk_f%:*}
    _KKLASS_CLASS_SITE[$1]=$2
    _KKLASS_CLASS_SOURCE[$1]=${__kk_f:-(no file)}
    _KKLASS_TAKEN[$1]=class
    unset '_KKLASS_DECL_SITE[$1]' '_KKLASS_CLASS_CKK[$1]'
    kk._class_gen
    if [[ ${__KK_LOADED[@]@a} == A ]]; then
        if [[ -n ${3-} ]]; then
            kk._unit_add_class "$3" "$1"
        else
            __kk_r=${RESULT-}
            if kk._unit_current; then kk._unit_add_class "$RESULT" "$1"; fi
            RESULT=$__kk_r
        fi
    fi
    return 0
}

# kk._unit_forget_class CLASS — the `kk.unit --forget` hook (kkore/kuse.sh,
# P4): drop CLASS's site records so the next source of its unit rebuilds it
# (and close a sink of it). rc 0; rc 2 for a name that is not an identifier.
kk._unit_forget_class() {
    [[ -n ${1-} ]] && kk._is_ident "$1" || return 2
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || return 0
    kk.decl._sink_close "$1"
    [[ -z ${_KKLASS_LAZY[$1]+x}${_KKLASS_LAZY_DONE[$1]+x} ]] || kk._lazy_drop "$1"   # a lazy class: its text and stubs go (H8)
    unset '_KKLASS_CLASS_SITE[$1]' '_KKLASS_CLASS_SOURCE[$1]' '_KKLASS_DECL_SITE[$1]' '_KKLASS_CLASS_CKK[$1]'
    kk._class_gen                       # (the class tables changed: image G5)
    return 0
}

# kk.class --forget CLASS — forget where CLASS was declared, so the next source
# of its file (a file without a unit header) rebuilds it instead of ignoring the
# declaration with a WARNING (U20). The class itself and its instances are NOT
# deleted: until the rebuild they keep working, and after it existing instances
# dispatch to the new method bodies. A unit's classes are forgotten with
# `kk.unit --forget UNIT`. rc 0 forgotten, 1 CLASS is not a registered (built)
# class, 2 a malformed call (silent, kk.debug — kcl §1).
kk.class() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk.class "$@"; return; }   # exact names (K3)
    if [[ ${1-} != --forget || $# -ne 2 ]]; then
        kk.debug "kk.class: usage: kk.class --forget CLASS"
        return 2
    fi
    if ! kk._is_ident "$2"; then
        kk.debug "kk.class --forget: not a class name: '$2'"
        return 2
    fi
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    [[ -n ${_KKLASS_CLASS_SITE[$2]+x} ]] || return 1
    # its live instances keep working, but a forgotten class is no longer
    # "registered": their names stop being protected from a class declaration
    # (kk._live_instance, round 5 review F3) — say so, once
    local -a __kk_insts=()
    kk._class_instances "$2"
    if (( ${#__kk_insts[@]} )); then
        kk.warn "kklass: WARNING: kk.class --forget $2: ${#__kk_insts[@]} live instance(s) of $2 (${__kk_insts[*]}) keep working, but their names are no longer protected from a class declaration until they are deleted"
    fi
    # a lazy class not loaded yet is loaded first: the class keeps working
    # until its rebuild, as an eager one does (kk._unit_forget_class drops it;
    # a class whose load failed is dropped as it is)
    case ${_KKLASS_LAZY[$2]-} in p*) kk._lazy_pre "$2" || : ;; esac
    kk._unit_forget_class "$2"
}

# kk._class_instances CLASS — the live instances of CLASS into the caller's
# array __kk_insts (round 5 review F3). There is no instance registry: the
# variable table is walked once — by first letter, `${!A@}` … `${!_@}`, which
# lists names without a fork — for X_class == CLASS with an associative X_data
# (namerefs are not followed, R14). Called by kk.class --forget only (rare).
kk._class_instances() {
    local __kk_n __kk_x
    for __kk_n in ${!A@} ${!B@} ${!C@} ${!D@} ${!E@} ${!F@} ${!G@} ${!H@} ${!I@} ${!J@} ${!K@} ${!L@} ${!M@} \
                  ${!N@} ${!O@} ${!P@} ${!Q@} ${!R@} ${!S@} ${!T@} ${!U@} ${!V@} ${!W@} ${!X@} ${!Y@} ${!Z@} \
                  ${!a@} ${!b@} ${!c@} ${!d@} ${!e@} ${!f@} ${!g@} ${!h@} ${!i@} ${!j@} ${!k@} ${!l@} ${!m@} \
                  ${!n@} ${!o@} ${!p@} ${!q@} ${!r@} ${!s@} ${!t@} ${!u@} ${!v@} ${!w@} ${!x@} ${!y@} ${!z@} ${!_@}; do
        [[ $__kk_n == *_class && ! -R $__kk_n ]] || continue
        [[ ${!__kk_n-} == "$1" ]] || continue
        __kk_x=${__kk_n%_class}
        kk._is_ident "$__kk_x" && [[ ! -R ${__kk_x}_data ]] || continue
        local -n __kk_ci_d=${__kk_x}_data
        [[ ${__kk_ci_d@a} == *A* ]] && __kk_insts+=("$__kk_x")
        unset -n __kk_ci_d
    done
    return 0
}

# ---------------------------------------------------------------------------
# Lazy classes (kklass/docs/dev/archive/LAZY_PLAN.md, option D; stage L0 = this
# loader, for the image start of L1). A lazy class is registered with its eval
# TEXT held in a string variable instead of being built: until its first use
# only its stubs and its parent scalar ${CLASS}_parent_class exist. The kklass
# registries (_KKLASS_CLASS_SITE / _SOURCE / _TAKEN, the generation, kkore's
# unit lists) are the registering caller's business and stay eager (H7). The
# first use loads it: its ancestors first, then one `eval` of the text, after
# which the class is what the eager build left (its functions and tables).
# Internal: no user verb; L1's image start registers the classes of an image
# that its units do not declare eager.
#
# kk._lazy_reg CLASS PARENT TEXT_VAR [STUB...] — register. TEXT_VAR names the
#   global string variable that holds the text; PARENT is the parent class
#   ('' for none), set now as ${CLASS}_parent_class (kk.derivesFrom and the
#   defineMethod warning walk it without a load: H5, H6). Each STUB is a NAME
#   of a function CLASS.NAME that triggers the load (default: new constructor
#   __decl_new_impl; give every CLASS.* function of the class when it has
#   static members, so a static call loads it too). A stub is
#       CLASS.NAME() { kk._lazy_load CLASS || return; CLASS.NAME "$@"; }
#   its first call loads the class (which replaces the stub) and calls the
#   real function again with every argument; its rc passes through. The
#   extglob / expand_aliases state (what the text parses under: the image key
#   holds it) is recorded with the class. rc 0; rc 1 CLASS is built (it has
#   ${CLASS}_class_methods) or lazy already; rc 2 a malformed call (kk.debug),
#   a TEXT without its end mark among them (checked here, once — LAZY_PLAN
#   §7.7: no longer at every load).
# kk._lazy_regtext OUTVAR CLASS PARENT TEXT_VAR [STUB...] — the registration
#   as TEXT for an image (LAZY_PLAN §7.1 Q2, stage L1: kkore's writer emits
#   it, the start sources it): OUTVAR = three kinds of lines — `declare -g
#   CLASS_parent_class=PARENT` (%q), one stub line per STUB (the text
#   kk._lazy_reg evaluates), `_KKLASS_LAZY[CLASS]=ENTRY` (%q: the state
#   kk._lazy_reg stores, the parse options of THIS shell — the writer's, which
#   the image key carries to every start). Sourced where no CLASS is built or
#   lazy, it leaves what `kk._lazy_reg CLASS PARENT TEXT_VAR STUB...` leaves
#   (kkore 032 compares the two). Checks and rc 2 as kk._lazy_reg (and
#   OUTVAR an identifier); no state is read or written but OUTVAR.
#
# The TEXT: bash text that defines the class's variables and its functions
#   (CLASS.*, __kkm.CLASS.*, __kkc.CLASS, in the `declare -f` form), evaluated
#   inside kk._lazy_need (so no `local` and no `return` in it), whose LAST line
#   is the end mark `__kk_lz_end=CLASS` (a newline after it or not). The parent
#   scalar and the kklass registries are not in it. It runs inside functions,
#   where a caller may hold a `local` of a table's name, so every variable is
#   written with `declare -g` (which skips the caller's locals), the
#   variables of one attribute set in ONE statement (the "ga" form, LAZY_PLAN
#   §7.6 / §7.7: one declare per kind costs less than one per name):
#     scalars      declare -g<ATTRS> NAME=VALUE NAME2=VALUE2 NAME3 ...
#     arrays       declare -g<ATTRS> NAME=([KEY]=VALUE ...) NAME2=() NAME3 ...
#   (ATTRS the attributes, `a` / `A` for an array — one statement per
#   attribute set; a NAME without `=` is declared without a value; KEY /
#   VALUE `printf %q` quoted). Only an array with a CR in a key or a value
#   is written on its own, `declare -g<ATTRS> NAME=()` then one
#   `NAME[KEY]=VALUE` line per element: Git-bash's bash 5.3 drops the CR
#   from a compound assignment. Such element lines would land in a caller's
#   local of that name (the one exception). The order of the statements is
#   free (every name is set once). The image writer (kkore kk._img__lazy)
#   emits this format; tests/157_LazyClasses.sh makes it from a built class
#   (lz_make).
#
# kk._lazy_need CLASS — load CLASS now if it is lazy and not loaded yet. Runs
#   under `local -; set +euaxv`, nocasematch off and the recorded parse options
#   (all put back on return), so a caller's set -e / set -u / set -a /
#   set -x / set -v / nocasematch / extglob does not matter (H17: set -a would
#   export every table it defines; -x / -v would trace the whole text). The
#   parent chain first (H1, H2: an instance or a method owner is always
#   loaded with every ancestor; an eager parent must be built; a parent
#   loaded already costs no call); the stubs removed (one `unset -f`); the
#   eval; the end mark checked as EXECUTED (an eval that stopped on the way,
#   at a syntax error, never reaches it; nor does a text cut after its
#   registration — kk._lazy_reg checked the end mark in the text once, an
#   image's texts are its writer's, inside the image's own end mark — which
#   is so evaluated up to its cut and fails here, with residue); the text
#   variable and the entry unset, the class marked loaded
#   (_KKLASS_LAZY_DONE). (A command of the text that fails WITHOUT stopping
#   the eval — `declare -g` or an element line on a readonly variable of the
#   class's name — is not seen here: L1's start-time clash check of the
#   image's names, decision 3a, refuses such a shell before anything is
#   registered. A name made readonly after the start, before the first use,
#   is not refused; and since one `declare -g` statement holds all the
#   arrays of one kind, it costs more than its own table: on bash 5.2 a
#   readonly one, on 5.3 a bad subscript, aborts the whole statement, so the
#   other arrays of that statement are lost as well, and the class is still
#   marked loaded.) A load inside a
#   subshell is lost with it and runs again in the parent, whose text is
#   still there (H15). rc 0 loaded (now or before); rc 1 the load
#   failed (kk.debug says why): when the class's own text failed it is marked
#   failed (f) — its stubs are back, its ${CLASS}_class_methods is unset (it
#   is "not a class" to kk.isAbstract, defineMethod, addSerializable, a
#   subclass) and every later use fails the same way; when only an ancestor
#   failed (or an eager parent is no class: forgotten) it stays registered.
#   A failed eval can leave residue (the variables and functions it defined
#   before it stopped); `kk.class --forget CLASS` and a rebuild clear it. rc 2
#   CLASS is not a lazy class (never registered, forgotten, or a shell that
#   does not own the tables).
# kk._lazy_load CLASS — the stubs' call: kk._lazy_need; on a failure one line
#   on stderr ("kklass: class CLASS cannot be loaded: WHY") and rc 1. A stub
#   called when CLASS is loaded already (its text defined the stub again)
#   fails the same way instead of recursing.
# kk._lazy_pre CLASS... — the hooks' call: kk._lazy_load each named class that
#   is lazy and not loaded yet; rc 1 when one failed. The hooks guard it with
#   `[[ -z ${_KKLASS_LAZY[*]+x} ]] ||`: a shell without lazy classes not
#   loaded pays one test.
# kk._lazy_drop CLASS — kk._unit_forget_class (H8) and kk._ckk_class: forget
#   CLASS's lazy state; a class not loaded loses its text and its stubs (its
#   rebuild defines them anew, and no old text is evaluated over it later).
#   Unlike an eager class, a lazy one not loaded yet is then gone until the
#   rebuild: after `kk.unit --forget` of its unit, CLASS.new answers 127 and
#   a lazy subclass fails to load ("its parent ... is not a class"), where an
#   eager class keeps working (LAZY_PLAN §7, Q7: kept so).
#
# _KKLASS_LAZY[CLASS] (identifiers; <US> = $'\x1f'), only while not loaded:
#   p<US>PARENT<US>OPTS<US>TEXT_VAR<US>STUBS   registered, not loaded
#   l<US>…                                     being loaded (a parent loop fails)
#   f<US>…                                     the load failed
# OPTS: e = extglob, a = expand_aliases on at registration. STUBS: the stub
# NAMEs, space-separated. A loaded class has no entry there (the hooks' guard
# goes quiet once every lazy class is loaded) but _KKLASS_LAZY_DONE[CLASS]=1.
#
# The hooks: every place that reads or writes a class's tables without an
# instance of it (LAZY_PLAN §2). declareClass and kk._build_class_runtime load
# the class itself (a re-declaration: the same-site warning, the snapshot of a
# redefinition, the sink's restore) and its parent chain (H4: every builder,
# the Pascal `build` and the declarative helpers copy or read the ancestors'
# tables after declareClass); kk.isAbstract (H5), _defineMethodType (H6) and
# addSerializable load the class when its tables are missing; kk.class
# --forget loads it before it forgets (the class keeps working until its
# rebuild); kk._unit_forget_class and kk._ckk_class (a cache's dump replaces
# the class) drop it; kk._ckk_built loads the lazy parent chain of a class a
# cache dumped (its dump reads the parent's body functions). The call path (kk._exec, kk._invoke, kk._call,
# kk._parent, kk._find_method, the CLASS.new template, the property
# accessors) has no hook: an instance exists only after its class and every
# ancestor are loaded. Fork-free.
kk._lazy_reg() {   # CLASS PARENT TEXT_VAR [STUB...]
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk._lazy_reg "$@"; return; }   # exact names (K3)
    local __kk_lz_c=${1-} __kk_lz_p=${2-} __kk_lz_v=${3-} __kk_lz_o="" __kk_lz_s="" __kk_lz_f
    if ! kk._is_ident "$__kk_lz_c" || ! kk._is_ident "$__kk_lz_v" \
       || { [ -n "$__kk_lz_p" ] && ! kk._is_ident "$__kk_lz_p"; }; then
        kk.debug "kk._lazy_reg: usage: kk._lazy_reg CLASS PARENT TEXT_VAR [STUB...] (identifiers; PARENT may be empty)"
        return 2
    fi
    if [[ -z ${!__kk_lz_v+x} ]]; then
        kk.debug "kk._lazy_reg $__kk_lz_c: no text variable '$__kk_lz_v'"
        return 2
    fi
    shift 3
    (( $# )) || set -- new constructor __decl_new_impl
    for __kk_lz_f in "$@"; do
        if ! kk._is_ident "$__kk_lz_f"; then
            kk.debug "kk._lazy_reg $__kk_lz_c: not a stub name: '$__kk_lz_f'"
            return 2
        fi
        __kk_lz_s+=" $__kk_lz_f"
    done
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    if declare -p "${__kk_lz_c}_class_methods" &>/dev/null; then
        kk.debug "kk._lazy_reg $__kk_lz_c: the class is built"
        return 1
    fi
    case ${_KKLASS_LAZY[$__kk_lz_c]-} in
        [plf]*) kk.debug "kk._lazy_reg $__kk_lz_c: the class is lazy already"; return 1 ;;
    esac
    # (the end mark, checked here once: a cut text is never registered)
    if [[ ${!__kk_lz_v} != *$'\n'"__kk_lz_end=$__kk_lz_c" && ${!__kk_lz_v} != *$'\n'"__kk_lz_end=$__kk_lz_c"$'\n' ]]; then
        kk.debug "kk._lazy_reg $__kk_lz_c: its text '$__kk_lz_v' has no end mark (cut or damaged)"
        return 2
    fi
    unset '_KKLASS_LAZY_DONE[$__kk_lz_c]'
    declare -g "${__kk_lz_c}_parent_class=$__kk_lz_p"
    kk._lazy_stubs "$__kk_lz_c" "${__kk_lz_s# }"
    kk._lazy_entry "$__kk_lz_c" "$__kk_lz_p" "$__kk_lz_v" "${__kk_lz_s# }"
    _KKLASS_LAZY[$__kk_lz_c]=$__kk_lz_o
    return 0
}

# kk._lazy_classvar SUFFIX — rc 0 when CLASS_SUFFIX names one of kklass's own
# per-class tables (what defineClass / declareClass / the pascal syntax and
# the static members create for a class: the method, property, decl and
# static tables, the bodies, the template, the constructor body ...), 1 for
# any other name. The one list of them: kkore's v2 image writer puts only
# these into a lazy class's text (every other CLASS_* variable of a unit
# stays eager — LAZY_PLAN L1 critic I2); kklass test 157 checks that every
# class variable a build makes is on it. Not instance state (X_class,
# X_data, X_lazy_*), not the registration's own ${CLASS}_parent_class.
kk._lazy_classvar() {
    case ${1-} in
        class_*|method_*|static_*|property_*|decl_*|_pascal_overrides|abstract_methods|constructor_body \
        |destructor_name|instance_template|has_nonpublic|lazy_inits|computed_getters|computed_setters) return 0 ;;
    esac
    return 1
}

# kk._lazy_entry CLASS PARENT TEXT_VAR "NAME..." -> __kk_lz_o (the caller's
# local): the _KKLASS_LAZY entry of a class registered now (state p, the
# parse options of this shell). kk._lazy_reg and kk._lazy_regtext.
kk._lazy_entry() {
    __kk_lz_o=""
    if [[ :$BASHOPTS: == *:extglob:* ]]; then __kk_lz_o+=e; fi
    if [[ :$BASHOPTS: == *:expand_aliases:* ]]; then __kk_lz_o+=a; fi
    __kk_lz_o=p$'\x1f'$2$'\x1f'$__kk_lz_o$'\x1f'$3$'\x1f'$4
}

kk._lazy_regtext() {   # OUTVAR CLASS PARENT TEXT_VAR [STUB...]
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk._lazy_regtext "$@"; return; }   # exact names (K3)
    local __kk_lz_r=${1-} __kk_lz_c=${2-} __kk_lz_p=${3-} __kk_lz_v=${4-} __kk_lz_o="" __kk_lz_s="" __kk_lz_f __kk_lz_t="" __kk_lz_q
    if ! kk._is_ident "$__kk_lz_r" || ! kk._is_ident "$__kk_lz_c" || ! kk._is_ident "$__kk_lz_v" \
       || { [ -n "$__kk_lz_p" ] && ! kk._is_ident "$__kk_lz_p"; }; then
        kk.debug "kk._lazy_regtext: usage: kk._lazy_regtext OUTVAR CLASS PARENT TEXT_VAR [STUB...] (identifiers; PARENT may be empty)"
        return 2
    fi
    shift 4
    (( $# )) || set -- new constructor __decl_new_impl
    for __kk_lz_f in "$@"; do
        if ! kk._is_ident "$__kk_lz_f"; then
            kk.debug "kk._lazy_regtext $__kk_lz_c: not a stub name: '$__kk_lz_f'"
            return 2
        fi
        __kk_lz_s+=" $__kk_lz_f"
    done
    printf -v __kk_lz_q 'declare -g %s_parent_class=%q\n' "$__kk_lz_c" "$__kk_lz_p"
    kk._lazy_stubtext "$__kk_lz_c" "${__kk_lz_s# }"
    kk._lazy_entry "$__kk_lz_c" "$__kk_lz_p" "$__kk_lz_v" "${__kk_lz_s# }"
    printf -v __kk_lz_o '_KKLASS_LAZY[%s]=%q\n' "$__kk_lz_c" "$__kk_lz_o"
    printf -v "$__kk_lz_r" '%s' "$__kk_lz_q$__kk_lz_t$__kk_lz_o"
    return 0
}

# kk._lazy_stubtext CLASS "NAME..." -> __kk_lz_t (the caller's local): the
# stubs' text, one line each (kk._lazy_stubs evaluates it, kk._lazy_regtext
# emits it).
kk._lazy_stubtext() {
    local __kk_lz_w=$2 __kk_lz_f
    __kk_lz_t=""
    while [ -n "$__kk_lz_w" ]; do
        __kk_lz_f=${__kk_lz_w%% *}
        __kk_lz_w=${__kk_lz_w#"$__kk_lz_f"}
        __kk_lz_w=${__kk_lz_w# }
        __kk_lz_t+="$1.$__kk_lz_f() { kk._lazy_load $1 || return; $1.$__kk_lz_f \"\$@\"; }"$'\n'
    done
}

# kk._lazy_stubs CLASS "NAME..." — define the stubs (one eval).
kk._lazy_stubs() {
    local __kk_lz_t
    kk._lazy_stubtext "$1" "$2"
    eval "$__kk_lz_t"
}

# kk._lazy_unstub CLASS "NAME..." — remove them: one `unset -f` (the NAMEs
# and CLASS are identifiers: split on the blank, no glob character).
kk._lazy_unstub() {
    [ -n "$2" ] || return 0
    local IFS=' '
    unset -f $1.${2// / $1.}
}

kk._lazy_need() {   # CLASS
    local - __kk_lz_c=${1-} __kk_lz_e __kk_lz_p __kk_lz_o __kk_lz_v __kk_lz_s __kk_lz_end="" __kk_lz_r=0 \
          __kk_lz_why="" __kk_lz_ncm=0 __kk_lz_eg="" __kk_lz_ea="" __kk_lz_x
    set +euaxv
    [[ ${__KKLASS_TABLES[@]@a} == A ]] && kk._is_ident "$__kk_lz_c" || return 2
    __kk_lz_e=${_KKLASS_LAZY[$__kk_lz_c]-}
    case $__kk_lz_e in
        '') [[ -n ${_KKLASS_LAZY_DONE[$__kk_lz_c]+x} ]] && return 0
            return 2 ;;
        l*) __kk_lz_why="its parent chain leads back to it" ;;
        f*) __kk_lz_why="an earlier load of it failed" ;;
    esac
    if [ -n "$__kk_lz_why" ]; then
        # kk._lazy_load's message (its local; a direct call has none)
        [[ -z ${__kk_lz_msg+x} ]] || __kk_lz_msg=$__kk_lz_why
        kk.debug "kklass: lazy class $__kk_lz_c not loaded: $__kk_lz_why"
        return 1
    fi
    __kk_lz_e=${__kk_lz_e#?$'\x1f'}
    __kk_lz_p=${__kk_lz_e%%$'\x1f'*}
    __kk_lz_e=${__kk_lz_e#*$'\x1f'}
    __kk_lz_o=${__kk_lz_e%%$'\x1f'*}
    __kk_lz_e=${__kk_lz_e#*$'\x1f'}
    __kk_lz_v=${__kk_lz_e%%$'\x1f'*}
    __kk_lz_s=${__kk_lz_e#*$'\x1f'}
    # the shell options: nocasematch off, the parse options of the registration
    if [[ :$BASHOPTS: == *:nocasematch:* ]]; then shopt -u nocasematch; __kk_lz_ncm=1; fi
    if [[ :$BASHOPTS: == *:extglob:* ]]; then
        if [[ $__kk_lz_o != *e* ]]; then shopt -u extglob; __kk_lz_eg=-s; fi
    elif [[ $__kk_lz_o == *e* ]]; then shopt -s extglob; __kk_lz_eg=-u; fi
    if [[ :$BASHOPTS: == *:expand_aliases:* ]]; then
        if [[ $__kk_lz_o != *a* ]]; then shopt -u expand_aliases; __kk_lz_ea=-s; fi
    elif [[ $__kk_lz_o == *a* ]]; then shopt -s expand_aliases; __kk_lz_ea=-u; fi
    __kk_lz_e=${_KKLASS_LAZY[$__kk_lz_c]}
    _KKLASS_LAZY[$__kk_lz_c]=l${__kk_lz_e:1}
    # the ancestors first: a lazy parent not loaded yet (or being loaded, or
    # failed) through its own load; a loaded one needs no call; an eager one
    # must be built (its method table: `@a` of a table with elements, else
    # the declare -p — an empty table shows no attributes there)
    if [ -n "$__kk_lz_p" ]; then
        if [[ -n ${_KKLASS_LAZY[$__kk_lz_p]-} ]]; then
            kk._lazy_need "$__kk_lz_p"
            __kk_lz_x=$?
        elif [[ -n ${_KKLASS_LAZY_DONE[$__kk_lz_p]+x} ]]; then
            __kk_lz_x=0
        else
            __kk_lz_x=2
        fi
        case $__kk_lz_x in
            1) __kk_lz_why="its parent $__kk_lz_p could not be loaded"; __kk_lz_r=1 ;;
            2) __kk_lz_x="${__kk_lz_p}_class_methods[@]"
               if [[ -z ${!__kk_lz_x@a} ]] && ! declare -p "${__kk_lz_p}_class_methods" &>/dev/null; then
                   __kk_lz_why="its parent $__kk_lz_p is not a class (forgotten?)"; __kk_lz_r=1
               fi ;;
        esac
    fi
    # (the end mark in the text is checked once, by kk._lazy_reg; an image's
    # texts are its writer's, inside the image's own end mark)
    if (( __kk_lz_r )); then
        _KKLASS_LAZY[$__kk_lz_c]=$__kk_lz_e               # not touched: still registered
    elif [[ -z ${!__kk_lz_v+x} ]]; then
        __kk_lz_why="its text variable $__kk_lz_v is gone"
        __kk_lz_r=1
    else
        kk._lazy_unstub "$__kk_lz_c" "$__kk_lz_s"
        eval "${!__kk_lz_v}"
        __kk_lz_r=$?
        if (( __kk_lz_r )) || [ "$__kk_lz_end" != "$__kk_lz_c" ]; then
            if (( __kk_lz_r )); then
                __kk_lz_why="the eval of its text failed (rc $__kk_lz_r) or stopped before the end mark"
            else
                __kk_lz_why="the eval of its text stopped before the end mark"
            fi
            __kk_lz_r=1
            unset -v "${__kk_lz_c}_class_methods"
            kk._lazy_stubs "$__kk_lz_c" "$__kk_lz_s"
        else
            unset -v "$__kk_lz_v"
            unset '_KKLASS_LAZY[$__kk_lz_c]'
            _KKLASS_LAZY_DONE[$__kk_lz_c]=1
        fi
    fi
    if (( __kk_lz_r )); then
        # failed for good, unless only its parent failed (then still registered)
        case ${_KKLASS_LAZY[$__kk_lz_c]-} in l*) _KKLASS_LAZY[$__kk_lz_c]=f${__kk_lz_e:1} ;; esac
        [[ -z ${__kk_lz_msg+x} ]] || __kk_lz_msg=$__kk_lz_why
        kk.debug "kklass: lazy class $__kk_lz_c not loaded: $__kk_lz_why"
    fi
    if (( __kk_lz_ncm )); then shopt -s nocasematch; fi
    if [ -n "$__kk_lz_eg" ]; then shopt "$__kk_lz_eg" extglob; fi
    if [ -n "$__kk_lz_ea" ]; then shopt "$__kk_lz_ea" expand_aliases; fi
    return "$__kk_lz_r"
}

kk._lazy_load() {   # CLASS
    local __kk_lz_rc __kk_lz_msg=""
    if [[ ${__KKLASS_TABLES[@]@a} == A ]] && kk._is_ident "${1-}" && [[ -n ${_KKLASS_LAZY_DONE[$1]+x} ]]; then
        # a stub that outlived the load (its text defined the stub again: a
        # dump of a class not loaded): calling the "real" one would recurse
        echo "kklass: class $1 cannot be loaded: it is loaded already, yet one of its stubs was called (its text defines that stub again)" >&2
        return 1
    fi
    kk._lazy_need "${1-}"
    __kk_lz_rc=$?
    (( __kk_lz_rc )) || return 0
    if (( __kk_lz_rc == 2 )); then
        echo "kklass: class ${1-} cannot be loaded: it has no lazy text (forgotten?)" >&2
    else
        echo "kklass: class ${1-} cannot be loaded: ${__kk_lz_msg:-its lazy text is damaged}" >&2
    fi
    return 1
}

kk._lazy_pre() {   # CLASS...
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || return 0
    local __kk_lz_c __kk_lz_rc=0
    for __kk_lz_c in "$@"; do
        [[ -n $__kk_lz_c && -n ${_KKLASS_LAZY[$__kk_lz_c]-} ]] || continue
        kk._lazy_load "$__kk_lz_c" || __kk_lz_rc=1
    done
    return "$__kk_lz_rc"
}

kk._lazy_drop() {   # CLASS
    [[ ${__KKLASS_TABLES[@]@a} == A ]] && kk._is_ident "${1-}" || return 0
    local __kk_lz_e=${_KKLASS_LAZY[$1]-} __kk_lz_v
    unset '_KKLASS_LAZY[$1]' '_KKLASS_LAZY_DONE[$1]'
    case $__kk_lz_e in
        [plf]$'\x1f'*) ;;
        *) return 0 ;;
    esac
    __kk_lz_e=${__kk_lz_e#?$'\x1f'*$'\x1f'*$'\x1f'}         # TEXT_VAR<US>STUBS
    __kk_lz_v=${__kk_lz_e%%$'\x1f'*}
    unset -v "$__kk_lz_v"
    kk._lazy_unstub "$1" "${__kk_lz_e#*$'\x1f'}"
    return 0
}

# ---------------------------------------------------------------------------
# Compiled caches (.ckk, uses U2b: C13, P9, U11). kklass_compiler.sh writes, per
# class, `if kk._ckk_class CLASS SITE; then <the dump>; kk._ckk_built CLASS; fi`
# after one `kk._ckk_begin UNIT REL ABS`, and `kk._ckk_end` at the end. A class
# loaded from a cache is so registered like a built one: declared again from
# another file it is a Duplicate identifier (before U2b it was replaced
# silently), from the same place a WARNING (U20) — and a cache whose class is
# already built from another place, or named like a verb or a namespace, skips
# that class's dump instead of overwriting it.
# SITE is the declaration site the compiler saw, the compiled source file as
# the placeholder $'\x1e'; kk._ckk_begin UNIT REL ABS resolves it to (first
# that applies):
#   1. the file autoloadClasses is loading (its local __kk_ckk_from: the source
#      made absolute; for a .kkp its runtime translation <cache>/<stem>.sh) —
#      so a cached and a runtime load of one source are the same site;
#   2. REL, the source relative to the cache's folder (P9, review R2: a project
#      moved together with its cache), when ABS is empty (a .kkp's runtime
#      translation, which need not exist) or that file exists;
#   3. the source UNIT by name, when the source is a unit and kbool is loaded:
#      the file `kk.uses UNIT` finds from the folder above the cache;
#   4. ABS, the absolute path at compile time.
# The source UNIT (uses U3 review R1): a cache holds the unit's CLASSES only —
# not its other file-scope code (its own `kk.uses`, helper functions, variables)
# — so a cache does NOT register the unit as loaded. Its classes are recorded
# as built from the unit's file (the resolved site above) and marked "from a
# cache" (_KKLASS_CLASS_CKK): a later `source` / `kk.uses` of that file runs the
# unit body normally (helpers, dependencies) and its declaration of such a
# class is skipped SILENTLY once — the cache already built it from that very
# place (a second declaration there is the usual U20 WARNING). The classes are
# filed under UNIT (kk.unit --forget UNIT drops them) unless UNIT is registered
# from another file; nothing about the unit itself (registration, namespace)
# is recorded here.

# The cache FORMAT (round 5 / P15, DR16a): a cache is a verbatim dump of what
# the runtime built, so a runtime change to what is dumped (P15: the static
# method dispatchers gained the scope-isolation shadow) makes every older cache
# stale. The compiler writes `kk._ckk_format N` right after `kk._ckk_begin`; a
# cache without that line is format 1 (before P15); format 2 = P15; format 3 =
# round 6 / P16 (the fat static dispatchers bind their static properties
# `local -n +x`, E1); format 4 = launch L7.2-K (on a bash that drops raw CRs
# when it parses — MSYS2/Cygwin — every raw CR in a dumped body is written as a
# `$'\r'` word, kk._fn_text_cr; a format-3 cache from such a bash lost them);
# format 5 = perf round K2 (every class has the bind template
# ${CLASS}_class_binds that the call path expands; a format-4 cache has
# none); format 6 = perf round K1 (every method / constructor body is a
# function __kkm.OWNER.METHOD / __kkc.CLASS, kk._body_fn, made again when the
# cache loads: `kk._body_fns_for CLASS` after the class's variables; a format-5
# cache has no such line); format 7 = round 7, fv ledger K-2 (what a func
# answers): the dumped `static func` dispatchers CLASS.M save the caller's
# RESULT and answer after the body (the instance rule: rc 0 prints RESULT,
# rc != 0 restores the caller's RESULT), and their dumped bodies
# CLASS.__static_M no longer end with the `kk._return "$RESULT"` line — a
# format-6 cache has the old dispatchers and bodies, which would still lose
# a `return 0` answer and mask a failing last command. Nothing else in the
# file changed: the stored body texts keep that line as the func marker, and
# the instance body functions are made again from them when a cache loads
# (format 6), so they follow the new rule from any cache; format 8 = FM-N37:
# the dumped static dispatchers end with `return "$__kk_status"` — the
# unquoted one of a format-7 cache answers 2 under an IFS with a digit in it.
# autoloadClasses rebuilds a cache of another format (kk._ckk_file_format;
# with --no-compile it runs the source instead); one sourced directly loads no class, says why once
# (kk._ckk_class) and its `source` returns 1 (kk._ckk_end). Caches older than
# uses U2b (no kk._ckk_begin at all) are not checked when sourced directly.
declare -g __KK_CKK_FORMAT=8

# kk._ckk_begin UNIT REL [ABS] — a compiled cache starts (see above).
kk._ckk_begin() {
    local __kk_d=${BASH_SOURCE[1]-} __kk_found __kk_f="" __kk_r=${2-}
    __KK_CKK_PATH=$__kk_d __KK_CKK_FMT=1 __KK_CKK_FMT_SAID=""
    [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
    case $__kk_d in
        */*|*\\*) __kk_d=${__kk_d%[/\\]*} ;;
        *) __kk_d=. ;;
    esac
    [[ $__kk_d == /* || $__kk_d == [A-Za-z]:* ]] || __kk_d=$PWD/$__kk_d
    [[ -z $__kk_r || $__kk_r == /* || $__kk_r == [A-Za-z]:* ]] || __kk_r=$__kk_d/$__kk_r
    if [[ -n ${__kk_ckk_from-} ]]; then
        __kk_f=$__kk_ckk_from
    elif [[ -n $__kk_r ]] && [[ -z ${3-} || -f $__kk_r ]]; then
        __kk_f=$__kk_r
    elif [[ -n ${1-} && ${__KK_LOADED[@]@a} == A ]] && declare -F kk._unit_find >/dev/null \
         && kk._unit_find "$1" "${__kk_d%[/\\]*}" 2>/dev/null; then
        __kk_f=$__kk_found
    else
        __kk_f=${3:-$__kk_r}
    fi
    [[ -z $__kk_f || $__kk_f == /* || $__kk_f == [A-Za-z]:* ]] || __kk_f=$PWD/$__kk_f
    __KK_CKK_FILE=$__kk_f
    __KK_CKK_SITE=""
    # the unit to file the classes under: ownership first (R14) — the registry
    # is subscripted by UNIT only in a shell that owns it, and only by an
    # identifier; a UNIT registered from another file gets nothing
    __KK_CKK_UNIT=""
    if [[ -n ${1-} && -n $__kk_f && ${__KK_LOADED[@]@a} == A ]] && kk._is_ident "$1" \
       && [[ -z ${__KK_UNITS[$1]+x} || ${__KK_UNITS[$1]} == "$__kk_f" || ${__KK_UNITS[$1]} -ef $__kk_f ]]; then
        __KK_CKK_UNIT=$1
    fi
    return 0
}

# kk._ckk_format N — the cache being loaded has format N (written by the
# compiler right after kk._ckk_begin).
kk._ckk_format() {
    __KK_CKK_FMT=${1-}
    return 0
}

# kk._ckk_file_format FILE -> REPLY: the format of the cache FILE (1 when it
# names none; empty + rc 1 when FILE cannot be read). Reads the header only
# (the line follows kk._ckk_begin, within the first lines), no fork.
kk._ckk_file_format() {
    local __kk_l __kk_n=0
    REPLY=""
    [[ -r $1 ]] || return 1
    REPLY=1
    while (( __kk_n++ < 40 )) && IFS= read -r __kk_l; do
        case $__kk_l in
            "kk._ckk_format "*) REPLY=${__kk_l#kk._ckk_format }; return 0 ;;
            "if kk._ckk_class "*) return 0 ;;
        esac
    done < "$1"
    return 0
}

# kk._ckk_class CLASS SITE — rc 0: load CLASS's dump (its resolved site is kept
# for kk._ckk_built); rc 1: skip it — already built from another place
# (Duplicate identifier), from the same place (WARNING), or a verb / namespace
# (printed by kk._class_verdict).
kk._ckk_class() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk._ckk_class "$@"; return; }   # exact names (K3)
    local __kk_site __kk_site_tty __kk_site_open __kk_taken_kind __kk_s=${2-}
    kk._is_ident "${1-}" || { echo "kklass: a compiled cache names an invalid class: '${1-}'" >&2; return 1; }
    if [[ -n ${__KK_CKK_FMT-} && $__KK_CKK_FMT != "$__KK_CKK_FORMAT" ]]; then
        if [[ -z ${__KK_CKK_FMT_SAID-} ]]; then
            __KK_CKK_FMT_SAID=1
            echo "kklass: the compiled cache '${__KK_CKK_PATH-}' has cache format $__KK_CKK_FMT, this kklass reads format $__KK_CKK_FORMAT (format 2: round 5 / P15 scope isolation; format 3: round 6 / P16 export-safe static bindings; format 4: CR-faithful method bodies on MSYS2/Cygwin; format 5: per-class field-bind templates; format 6: method bodies as functions; format 7: static funcs answer like funcs; format 8: static dispatchers return their status under any IFS); its classes are not loaded — recompile it: bash kklass_compiler.sh SOURCE CACHE (autoloadClasses without --no-compile rebuilds it)" >&2
        fi
        return 1
    fi
    __kk_s=${__kk_s//$'\x1e'/${__KK_CKK_FILE-}}
    kk._class_verdict "$1" "$__kk_s" || return 1
    # a lazy class of this name: the dump replaces it whole (LAZY_PLAN H8)
    [[ -z ${_KKLASS_LAZY[$1]+x}${_KKLASS_LAZY_DONE[$1]+x} ]] || kk._lazy_drop "$1"
    __KK_CKK_SITE=$__kk_site
    return 0
}

# kk._ckk_built CLASS — the dump of CLASS is loaded: register it (site; filed
# under the cache's source unit when it has one, else the unit being loaded)
# and mark it built from a cache (R1: its source's own declaration is then
# skipped silently).
kk._ckk_built() {
    # a lazy parent (chain) is loaded now: the dump reads its body functions
    # (LAZY_PLAN H4); when it cannot be, the class is not built
    if [[ -n ${_KKLASS_LAZY[*]+x} ]]; then
        local __kk_pv=${1}_parent_class
        if ! kk._lazy_pre "${!__kk_pv-}"; then
            unset -v "${1}_class_methods"; unset -f "$1.new"   # not a class, no parent to a subclass
            echo "kklass: class '$1' of a compiled cache not built: its parent class '${!__kk_pv-}' cannot be loaded" >&2
            return 1
        fi
    fi
    kk._class_register "$1" "${__KK_CKK_SITE-}" "${__KK_CKK_UNIT-}" || return
    _KKLASS_CLASS_CKK[$1]=1
}

# kk._ckk_end — the cache is loaded. rc 1 when its classes were refused for
# their cache format (P15 review F6): `source old.ckk.sh || exit` stops.
kk._ckk_end() {
    local __kk_rc=0
    [[ -z ${__KK_CKK_FMT_SAID-} ]] || __kk_rc=1
    unset __KK_CKK_FILE __KK_CKK_SITE __KK_CKK_UNIT __KK_CKK_PATH __KK_CKK_FMT __KK_CKK_FMT_SAID
    return "$__kk_rc"
}

# Scratch global used by kk._find_method to return the resolving class
# without forking a subshell.
declare -g __kk_find_class=""

kk._return() {
    local return_value="$1"

    # -v, not `declare -p ... &>/dev/null`: declare -p formats the variable
    # (and every enclosing scope lookup) on every function return (P4b).
    if [[ -v __kk_return_set ]]; then
        __kk_return_set=1
        __kk_return_value="$return_value"
    fi

    RESULT="$return_value"

    # Automatically emit the value if we're in a subshell context.
    # printf, not `echo -n`: a returned value is DATA and must round-trip
    # verbatim. `echo` parses leading `-e`/`-n`/`-E`/`-neE` as its own options
    # and prints nothing, so `$(L.Get 0)` lost every such element while the
    # direct-call RESULT path stayed correct (kcl review 2026-09-06, G1-13/G2-03).
    if [[ $BASH_SUBSHELL -gt 0 && "${__kk_return_silent:-0}" != "1" ]]; then
        printf '%s' "$return_value"
        return
    fi
}

# kk._fret — what a func answers (fv ledger K-2, kklass round 7, owner
# decisions 2026-11-17: option A, rule S2). THE CORE's tail calls it after
# the body of a FUNC that did not call kk._return (its body function marked
# the dispatcher's frame: __kk_return_set=2, see kk._body_fn). It runs in the
# dispatcher's frame and reads its locals through dynamic scope: __kk_cv = the
# body's rc, __kk_caller_result. rc 0: the func answers with what RESULT holds
# now, however the body ended (fell off the end, `return`, `return 0`, a last
# `inherited …`), printed once inside `$( )` unless silent — the same test as
# kk._return. rc != 0: the caller's RESULT, nothing printed (S2; to answer a
# value WITH a failure the body writes `kk._return V; return N`). Never fails
# (an `if` without a taken branch is rc 0): set -e safe.
kk._fret() {
    if (( __kk_cv )); then RESULT=$__kk_caller_result
    elif (( BASH_SUBSHELL )) && [[ ${__kk_return_silent:-0} != 1 ]]; then printf '%s' "${RESULT-}"; fi
}

kk.call_silent() {
    local instance_name="$1"
    local method_name="$2"
    shift 2

    local had_silent=0
    local previous_silent=""
    if [[ ${__kk_return_silent+x} ]]; then
        had_silent=1
        previous_silent="$__kk_return_silent"
    fi

    __kk_return_silent=1
    "${instance_name}.call" "$method_name" "$@"
    local call_status=$?
    local call_result="$RESULT"

    if (( had_silent )); then
        __kk_return_silent="$previous_silent"
    else
        unset __kk_return_silent
    fi

    RESULT="$call_result"
    return "$call_status"
}

# ---------------------------------------------------------------------------
# kk._fn_text NAME VAR — VAR = the `declare -f NAME` text with every trailing
# newline stripped, i.e. exactly what `VAR=$(declare -f NAME)` gave, WITHOUT
# the fork (round 5 / P14, finding K1, decision DR18). rc 1 and VAR="" when
# NAME is not a function; rc 2 when VAR is not an identifier or starts with
# this helper's own `__kk_ft` (VAR is assigned by `printf -v`, so it lands in
# the caller's local of that name).
#
# Why: a `$( )` costs 12-33 ms on MSYS/Cygwin, and the class build captured a
# function text per Pascal method — 741 forks, ~86 % of a fresh
# `kk.uses dateutils` (critic r5a C1-C7).
#
# How: the shell keeps two READ descriptors (R, R2) on one scratch file that
# is already deleted. A capture appends
#   MARKER / the `declare -f NAME` text / MARKER
# to the file and reads back with `read -N 16777216 <&R` exactly what was
# appended (R's offset follows the end; the read ends at end of file). Round
# 6 / P17 (E5, DR24): `read -N`, not `read -d ''` — on both MSYS bashes
# `read -d ''` issues one read() per BYTE; `-N` on a regular file reads in
# blocks (one capture inside a build: 6-line method 0.52 → 0.28 ms on 5.2,
# 0.44 → 0.24 ms on 5.3; 60 lines 2.4 → 0.58 / 2.3 → 0.49 ms). Behaviour
# difference: `-d ''` stopped at a NUL byte, `-N` drops NUL bytes (not
# counted) and reads on. A `declare -f` text never holds a NUL, so only a
# foreign writer could put one there, and its bytes still have to pass the
# acceptance checks below; a text longer than 16777216 characters is not
# read whole and falls back to `$( )` like any capture out of step (test 145
# F19). The write side is opened through FDDIR/R
# (FDDIR = /proc/PID/fd, else /dev/fd):
# for the one command of each capture, or — between kk._fn_text_hold and
# kk._fn_text_release, which `build` puts around its extraction loop — once
# per class build. So no WRITE descriptor outlives a class build, and a
# process the shell starts later inherits only the two read descriptors
# (review P14 F2). MARKER is `$SRANDOM.$SRANDOM`, new per capture; what is
# read must be exactly MARKER, the `NAME () ` line, …, MARKER — the marker
# EXACTLY twice, nothing after the second one — else this call falls back to
# `$( )`: a process that writes into the file (it would have to reopen it
# itself) cannot forge or extend a capture, not even one that saw the
# in-flight marker and appended `NAME () {…}` + MARKER before the text
# (round 2 of the review). Trust boundary: a child running as the same user
# could change the user's scripts anyway; the file is mode 0600 (below), so a
# child running as ANOTHER user (runuser/setpriv keep descriptors) cannot
# reopen it for writing.
# Where FDDIR is /dev/fd the capture is OFF (launch L3.5, PORTING H13):
# kk._fn_text_open refuses before it creates anything, and every capture is
# the `$( )` fallback, silently. There an open of /dev/fd/N is a dup(N) that
# keeps N's access mode (FreeBSD's pkg bash emulates /dev/fd itself, with or
# without fdescfs; macOS's /dev/fd is a dup too), so the append through the
# read-only R failed with EBADF on every capture (three out of step, then
# off; FreeBSD's stdio even printed the `write error` past a `2>&-`). A
# WRITABLE inherited descriptor is no way out: a child holding it (another
# user too) could poll R for the in-flight marker and pwrite a whole forged
# `NAME () {…}` between the two markers in place, before the read — the
# markers stop an appending writer only. Builds there pay one `$( )` per
# method (FreeBSD 15.1: 28-33 ms per 15-method class; a working capture
# measured ~16 there).
# Before every capture `-ef` checks that the descriptors are still one file:
# a caller who reopened one of the numbers (`exec 11>file`) is never written
# to or read from (F1) — the numbers are forgotten, not closed (they are the
# caller's now).
#
# Setup (kk._fn_text_open), once per shell (a subshell opens its own pair and
# never touches the parent's numbers), again after ~256 KB of captured text:
# an `rm` is found FIRST (/usr/bin/rm, /bin/rm, else the one PATH hashes;
# called through `command`, so no function can stand in for it); the name
# ${TMPDIR:-/tmp}/kbool_fntext.PID.SRANDOM.SRANDOM (never the caller's
# $RANDOM: F3/F4) is skipped when anything exists there (-e / -L: a planted
# FIFO or a symlink to /dev/tty is never opened); it is created under
# noclobber (which refuses only an existing REGULAR file — hence the -e/-L
# test before and the -f test after) and under `umask 077` (mode 0600; the
# caller's umask is restored at once — see kk._fn_text_open; on MSYS/Cygwin
# `noacl` mounts the mode is not stored at all: the file gets the Windows ACL
# of TMPDIR, the per-user %TEMP% by default); the read descriptors must be that file
# (-ef); the creating descriptor is closed and the file removed (the `rm` is
# the one process started per setup). A failed delete leaves that ONE file,
# says so (kk.warn) and switches the capture off for this shell (F5); so do
# three out-of-step captures or 16 setups in one shell (F6). Off = every
# capture is a plain `$( )`. No private 0700 directory: mkdir would be one
# more process per setup; the file lives for the few microseconds between
# its creation and the rm, under a name that cannot be predicted.
#
# State: the indexed array __kk_ft = (PID R R2 CHARS FAILS SETUPS W HOLD FDDIR).
# An array cannot come from the environment, so its attribute is the
# ownership test (R14); it is reset whenever PID is not this process. Each
# load of kklass.sh closes this shell's descriptors (when still its own).
kk._fn_text() {   # NAME VAR
    case ${2-} in
        ""|*[!A-Za-z0-9_]*|*[![:ascii:]]*|[0-9]*|__kk_ft*) return 2 ;;
    esac
    local __kk_ft_t= __kk_ft_m
    if [[ ${__kk_ft[0]+${__kk_ft@a}} != a* || ${__kk_ft[0]} != "$BASHPID" ]]; then
        kk._fn_text_reset                       # this process's state (R14)
    fi
    if [[ -n ${__kk_ft[1]} ]]; then
        if [[ -n ${__kk_ft[6]} ]]; then          # held write side: still one file?
            [[ ${__kk_ft[8]}/${__kk_ft[6]} -ef ${__kk_ft[8]}/${__kk_ft[1]} ]] \
                || __kk_ft[1]="" __kk_ft[2]="" __kk_ft[6]="" __kk_ft[4]=$(( __kk_ft[4] + 1 ))
        elif [[ ! ${__kk_ft[8]}/${__kk_ft[1]} -ef ${__kk_ft[8]}/${__kk_ft[2]} ]]; then
            __kk_ft[1]="" __kk_ft[2]="" __kk_ft[4]=$(( __kk_ft[4] + 1 ))   # not ours any more: forget
        fi
        if [[ -n ${__kk_ft[1]} ]] && (( __kk_ft[3] > 262144 )); then
            kk._fn_text_close                    # size cap: a fresh file
        fi
    fi
    if [[ -n ${__kk_ft[1]} ]] || kk._fn_text_open; then
        local __kk_ft_r=${__kk_ft[1]} __kk_ft_w=${__kk_ft[6]}   # (a trap may change the state)
        __kk_ft_m="#kk_ft.$SRANDOM.$SRANDOM"
        # one 2>/dev/null for the write and the read, never 2>&- (a libc may
        # keep a failed error write and print it later: FreeBSD's does, H13);
        # `|| :` — a redirection that cannot be opened must not end a set -e caller
        {
            if [[ -n $__kk_ft_w ]]; then
                # unquoted on purpose: bash 5.1 declare -f prints >&"W" as &> W (launch L4.3)
                { printf '%s\n' "$__kk_ft_m"; declare -f -- "$1"; printf '%s\n' "$__kk_ft_m"; } >&$__kk_ft_w
            else
                { printf '%s\n' "$__kk_ft_m"; declare -f -- "$1"; printf '%s\n' "$__kk_ft_m"; } >>"${__kk_ft[8]}/$__kk_ft_r"
            fi && { IFS= read -r -N 16777216 -u "$__kk_ft_r" __kk_ft_t || :; }   # P17: -N (see above)
        } 2>/dev/null || :
        if [[ $__kk_ft_t == "$__kk_ft_m"$'\n'"$__kk_ft_m"$'\n' ]]; then
            printf -v "$2" ''                    # NAME is not a function: what $( ) gave
            return 1
        fi
        if [[ $__kk_ft_t == "$__kk_ft_m"$'\n'"$1 () "$'\n'*$'\n'"$__kk_ft_m"$'\n' ]]; then
            __kk_ft[3]=$(( __kk_ft[3] + ${#__kk_ft_t} ))
            # MARKER\n + text\n + MARKER\n -> text (declare -f ends with one \n)
            __kk_ft_t=${__kk_ft_t:${#__kk_ft_m}+1:${#__kk_ft_t}-2*${#__kk_ft_m}-3}
            # the marker EXACTLY twice: a writer that saw it in flight and
            # appended `NAME () {…}` + MARKER before the text is refused
            # (round 2 of the P14 review); the pattern above already ends
            # the read at the closing marker
            if [[ $__kk_ft_t != *"$__kk_ft_m"* ]]; then
                while [[ $__kk_ft_t == *$'\n' ]]; do __kk_ft_t=${__kk_ft_t%$'\n'}; done
                printf -v "$2" '%s' "$__kk_ft_t"
                return 0
            fi
        fi
        # out of step (a trap captured inside this capture, a process read
        # from or wrote into the file, a number closed): count it, close the
        # descriptors when they are still ours (else forget them), fork once
        __kk_ft[4]=$(( __kk_ft[4] + 1 ))
        kk._fn_text_close
    fi
    __kk_ft_t=$(declare -f -- "$1") || { printf -v "$2" ''; return 1; }
    printf -v "$2" '%s' "$__kk_ft_t"
}

# kk._fn_text_reset — a fresh state for this process: no descriptors, counters
# 0, the descriptor directory (/proc/PID/fd when there is one — its `-ef` is
# ~30 % cheaper on cygwin than /dev/fd's — else /dev/fd).
kk._fn_text_reset() {
    __kk_ft=("$BASHPID" "" "" 0 0 0 "" "" /dev/fd)
    [[ ! -d /proc/$BASHPID/fd ]] || __kk_ft[8]=/proc/$BASHPID/fd
    return 0
}

# kk._fn_text_hold / kk._fn_text_release — `build` holds the write side of
# the pair for its extraction loop (one open per class instead of one per
# method). A hold is not counted: the next release (or the next load of
# kklass.sh) closes it. Both are no-ops on a state that is not this process's.
kk._fn_text_hold() {
    if [[ ${__kk_ft[0]+${__kk_ft@a}} != a* || ${__kk_ft[0]} != "$BASHPID" ]]; then
        kk._fn_text_reset
    fi
    __kk_ft[7]=1
    [[ -n ${__kk_ft[1]} && -z ${__kk_ft[6]} ]] && kk._fn_text_wopen
    return 0
}
kk._fn_text_release() {
    [[ ${__kk_ft[0]+${__kk_ft@a}} == a* && ${__kk_ft[0]} == "$BASHPID" ]] || return 0
    __kk_ft[7]=""
    local __kk_ft_w=${__kk_ft[6]}
    __kk_ft[6]=""
    if [[ -n $__kk_ft_w && $__kk_ft_w != *[!0-9]* && ${__kk_ft[8]}/$__kk_ft_w -ef ${__kk_ft[8]}/${__kk_ft[1]} ]]; then
        { exec {__kk_ft_w}>&-; } 2>/dev/null
    fi
    return 0
}
# kk._fn_text_wopen — open the held write side through FDDIR/R (append).
kk._fn_text_wopen() {
    local __kk_ft_w=""
    [[ ${__kk_ft[8]}/${__kk_ft[1]} -ef ${__kk_ft[8]}/${__kk_ft[2]} ]] || return 1
    { exec {__kk_ft_w}>>"${__kk_ft[8]}/${__kk_ft[1]}"; } 2>/dev/null || return 1
    if [[ ${__kk_ft[8]}/$__kk_ft_w -ef ${__kk_ft[8]}/${__kk_ft[1]} ]]; then
        __kk_ft[6]=$__kk_ft_w
        return 0
    fi
    { exec {__kk_ft_w}>&-; } 2>/dev/null
    return 1
}

# kk._fn_text_close — close this shell's descriptors when they still are one
# file (still ours); otherwise only forget them. Always leaves no pair.
kk._fn_text_close() {
    local __kk_ft_x=${__kk_ft[1]-} __kk_ft_y=${__kk_ft[2]-} __kk_ft_w=${__kk_ft[6]-}
    __kk_ft[1]="" __kk_ft[2]="" __kk_ft[6]=""
    [[ -n $__kk_ft_x && $__kk_ft_x != *[!0-9]* && -n $__kk_ft_y && $__kk_ft_y != *[!0-9]* && $__kk_ft_x != "$__kk_ft_y" ]] || return 0
    [[ ${__kk_ft[8]}/$__kk_ft_x -ef ${__kk_ft[8]}/$__kk_ft_y ]] || return 0
    if [[ -n $__kk_ft_w && $__kk_ft_w != *[!0-9]* && $__kk_ft_w != "$__kk_ft_x" && $__kk_ft_w != "$__kk_ft_y" \
          && ${__kk_ft[8]}/$__kk_ft_w -ef ${__kk_ft[8]}/$__kk_ft_x ]]; then
        { exec {__kk_ft_w}>&-; } 2>/dev/null
    fi
    { exec {__kk_ft_x}<&- {__kk_ft_y}<&-; } 2>/dev/null
    return 0
}

# kk._fn_text_open — set up this shell's pair (see kk._fn_text); rc 1 = not
# now (switched off, FDDIR /dev/fd, no rm, no SRANDOM, TMPDIR not writable, a name taken …):
# the capture falls back to `$( )`. The scratch file is created mode 0600
# (`umask 077` around its creation): no other user can open it, not even
# through a descriptor a privilege-dropping child inherited (round 2 of the
# P14 review). bash cannot read its umask without a fork, so `umask` first
# writes the caller's mask into a probe file next to it (created under the
# caller's own mask, holding nothing but that mask), it is read back, and
# restored right after the creation; one `rm` deletes both files.
kk._fn_text_open() {
    local - __kk_ft_f __kk_ft_rm="" __kk_ft_w="" __kk_ft_x="" __kk_ft_y="" __kk_ft_p="" __kk_ft_u="" \
          __kk_ft_pc=0 __kk_ft_ok=0 __kk_ft_a=$SRANDOM __kk_ft_b=$SRANDOM
    (( __kk_ft[4] < 3 && __kk_ft[5] < 16 )) || return 1
    if [[ ${__kk_ft[8]} == /dev/fd ]]; then                      # H13: off there (see kk._fn_text)
        __kk_ft[4]=99
        return 1
    fi
    __kk_ft[5]=$(( __kk_ft[5] + 1 ))
    if [[ -z $__kk_ft_a || $__kk_ft_a == "$__kk_ft_b" ]]; then   # SRANDOM is not bash's (unset)
        __kk_ft[4]=99
        return 1
    fi
    if [[ -x /usr/bin/rm ]]; then __kk_ft_rm=/usr/bin/rm
    elif [[ -x /bin/rm ]]; then __kk_ft_rm=/bin/rm
    elif hash rm 2>/dev/null; then __kk_ft_rm=${BASH_CMDS[rm]-}
    fi
    [[ -n $__kk_ft_rm ]] || { __kk_ft[4]=99; return 1; }
    __kk_ft_f=${TMPDIR:-/tmp}/kbool_fntext.$BASHPID.$__kk_ft_a.$__kk_ft_b
    if [[ -e $__kk_ft_f || -L $__kk_ft_f || -e $__kk_ft_f.u || -L $__kk_ft_f.u ]]; then   # never open what is there
        __kk_ft[4]=$(( __kk_ft[4] + 1 ))
        return 1
    fi
    set -C
    # the caller's umask, through the probe file
    { exec {__kk_ft_p}>"$__kk_ft_f.u"; } 2>/dev/null || { __kk_ft[4]=$(( __kk_ft[4] + 1 )); return 1; }
    if [[ -f ${__kk_ft[8]}/$__kk_ft_p ]]; then                   # a regular file: created now
        __kk_ft_pc=1
        # unquoted on purpose: bash 5.1 declare -f prints >&"W" as &> W (launch L4.3)
        umask >&$__kk_ft_p
        { IFS= read -r __kk_ft_u <"$__kk_ft_f.u"; } 2>/dev/null || __kk_ft_u=""
    fi
    { exec {__kk_ft_p}>&-; } 2>/dev/null
    if [[ -n $__kk_ft_u && $__kk_ft_u != *[!0-7]* ]]; then
        umask 077
        { exec {__kk_ft_w}>"$__kk_ft_f"; } 2>/dev/null || __kk_ft_w=""
        umask "$__kk_ft_u"                                       # restored at once
    fi
    if [[ -n $__kk_ft_w ]]; then
        if [[ -f ${__kk_ft[8]}/$__kk_ft_w ]] \
           && { exec {__kk_ft_x}<"$__kk_ft_f"; } 2>/dev/null && { exec {__kk_ft_y}<"$__kk_ft_f"; } 2>/dev/null \
           && [[ ${__kk_ft[8]}/$__kk_ft_w -ef ${__kk_ft[8]}/$__kk_ft_x && ${__kk_ft[8]}/$__kk_ft_w -ef ${__kk_ft[8]}/$__kk_ft_y ]]; then
            __kk_ft_ok=1
        fi
        { exec {__kk_ft_w}>&-; } 2>/dev/null
    fi
    # one rm for what this call created (a name it did not create is kept)
    if [[ -n $__kk_ft_w ]] && (( __kk_ft_pc )); then
        command "$__kk_ft_rm" -f -- "$__kk_ft_f" "$__kk_ft_f.u" 2>/dev/null
    elif [[ -n $__kk_ft_w ]]; then
        command "$__kk_ft_rm" -f -- "$__kk_ft_f" 2>/dev/null
    elif (( __kk_ft_pc )); then
        command "$__kk_ft_rm" -f -- "$__kk_ft_f.u" 2>/dev/null
    fi
    if (( __kk_ft_pc )) && [[ -e $__kk_ft_f.u && ! -L $__kk_ft_f.u ]] \
       || [[ -n $__kk_ft_w && -e $__kk_ft_f && ! -L $__kk_ft_f ]]; then
        __kk_ft_ok=0 __kk_ft[4]=99                              # not deleted: said once, off
        kk.warn "kklass: cannot delete the scratch file '$__kk_ft_f' (or its '.u' probe); class builds use \$( ) in this shell (remove it)"
    fi
    if (( __kk_ft_ok )); then
        __kk_ft[1]=$__kk_ft_x __kk_ft[2]=$__kk_ft_y __kk_ft[3]=0 __kk_ft[6]=""
        [[ -z ${__kk_ft[7]} ]] || kk._fn_text_wopen || :   # inside a build: hold the write side
        return 0
    fi
    [[ -z $__kk_ft_x ]] || { exec {__kk_ft_x}<&-; } 2>/dev/null
    [[ -z $__kk_ft_y ]] || { exec {__kk_ft_y}<&-; } 2>/dev/null
    (( __kk_ft[4] >= 99 )) || __kk_ft[4]=$(( __kk_ft[4] + 1 ))
    return 1
}
# kklass.sh is (re)loaded: close this shell's descriptors when they are its
# own; never trust a __kk_ft value that came from the environment (R14). The
# pid / fd state is never load image state (kklass/docs/dev/archive/IMAGE_PLAN.md §4):
# it lives in kklass's settings hook (kkore kk.settings), which an image start
# runs again. Also there: the KKLASS_EXPORT_FUNCTIONS warning (see the end of
# this file). (Named kklass._*, not kk._*: a hook is a function of the unit.)
kklass._settings() {
    if [[ ${__kk_ft[0]+${__kk_ft@a}} == a* && ${__kk_ft[0]} == "$BASHPID" ]]; then kk._fn_text_close; fi
    unset -v __kk_ft
    if [[ -n ${KKLASS_EXPORT_FUNCTIONS-} ]]; then
        kk.warn "kklass: WARNING: KKLASS_EXPORT_FUNCTIONS is no longer supported and is ignored (nothing is exported); a child shell loads kbool itself: source kbool.sh; kk.uses kklass"
    fi
    return 0
}
kk.settings kklass._settings __kk_ft || return

# ---------------------------------------------------------------------------
# kk._fn_text_cr VAR — VAR holds a `declare -f` text (what kk._fn_text gives);
# make it survive the re-parse (eval / source) kklass gives it (launch
# L7.2-K). rc 0 = VAR can be re-parsed as it now is (changed or not); rc 1 =
# no faithful rewrite was found and VAR is left as it was; rc 2 = VAR is not
# an identifier or starts with this helper's own `__kk_fc`.
#
# Why: `declare -f` prints a word $'\r' (or $'a\rb', …) with its bytes RAW,
# in the quoting the parser gave the translated word: inside a single-quoted
# segment '…' (unquoted words, patterns, $( ), here-strings, the pattern of a
# double-quoted ${x%…}) or bare inside a double-quoted ${x:-…} / ${x=…} /
# ${x+…} / ${x?…} word. The MSYS2 and Cygwin bashes (5.2.37, 5.3.9 and Git
# for Windows' 5.3.15 measured) DROP every raw CR byte of a text they parse —
# eval, source and bash -c alike; no other byte 0x01..0x1F or 0x7F — so a
# method body re-parsed from that text lost its CRs: `local cr=$'\r'` ran as
# `local cr=''` and `[[ $x == *$'\r'* ]]` matched every string. Linux bash
# keeps the raw CR; there this helper changes nothing.
#
# How: nothing to do when the text holds no CR or the parser keeps one (one
# eval probe per call — no state, so nothing in the environment can switch
# the probe off). Else each raw CR becomes an ANSI-C escape the parser turns
# back into that CR in its context: '$'\r'' (close the quote, the escape,
# reopen) inside a single-quoted segment, $'\r' in the ${x:-…} form. bash
# itself decides which: the rewritten text is eval'd as the function
# __kk_fc_probe, and its `declare -f` text must be exactly what that form
# predicts — the original with the CR printed as ''<CR>'' for '$'\r'' (the
# parser single-quotes the translated CR between the two quotes it closes
# and reopens: 'a<CR>b' comes back as 'a''<CR>''b', the same word), as the
# bare <CR> for $'\r'. The printer prints what was parsed, so a CR comes back
# like that only where the escape was translated in a context that quotes
# the same way: any other context prints the escape's text itself. First
# every CR as '$'\r'' (one probe); if that is not the prediction, CR by CR
# from the left, the CRs after the one being decided left out of both texts
# (a dropped CR prints as if it had never been there). A CR neither form
# reproduces leaves VAR unchanged (rc 1 — the CRs are dropped as before).
# Each round trip of a rewritten text through `declare -f` and this helper
# adds one '' pair per CR (the same word again). No $'\r' word in this body
# (kklass_serializable.sh's rule): the CR comes from printf.
kk._fn_text_cr() {   # VAR
    case ${1-} in
        ""|*[!A-Za-z0-9_]*|*[![:ascii:]]*|[0-9]*|__kk_fc*) return 2 ;;
    esac
    local __kk_fc_t=${!1} __kk_fc_cr __kk_fc_p=
    printf -v __kk_fc_cr '\r'
    [[ $__kk_fc_t == *"$__kk_fc_cr"* ]] || return 0
    eval "__kk_fc_p='$__kk_fc_cr'"
    [[ -z $__kk_fc_p ]] || return 0                       # the parser keeps a CR (Linux)
    local __kk_fc_h=${__kk_fc_t%%$'\n'*}
    [[ $__kk_fc_t == *$'\n'* && $__kk_fc_h == ?*' () ' && $__kk_fc_h != *"$__kk_fc_cr"* ]] || return 1
    local __kk_fc_b=${__kk_fc_t#*$'\n'} __kk_fc_w __kk_fc_y __kk_fc_d __kk_fc_l __kk_fc_f __kk_fc_i __kk_fc_n
    local __kk_fc_a=\'\$\'\\r\'\' __kk_fc_e=\$\'\\r\'      # '$'\r''  and  $'\r'
    local __kk_fc_q="''$__kk_fc_cr''"                     # how '$'\r'' prints back
    __kk_fc_w=${__kk_fc_b//"$__kk_fc_cr"/"$__kk_fc_a"}
    if kk._fn_text_cr_try "$__kk_fc_w" "${__kk_fc_b//"$__kk_fc_cr"/"$__kk_fc_q"}"; then
        printf -v "$1" '%s' "$__kk_fc_h"$'\n'"$__kk_fc_w"
        return 0
    fi
    # CR by CR: the segments between the CRs, and the CR-less rest after each
    local -a __kk_fc_s=() __kk_fc_r=()
    __kk_fc_y=$__kk_fc_b
    while [[ $__kk_fc_y == *"$__kk_fc_cr"* ]]; do
        __kk_fc_s+=("${__kk_fc_y%%"$__kk_fc_cr"*}")
        __kk_fc_y=${__kk_fc_y#*"$__kk_fc_cr"}
    done
    __kk_fc_s+=("$__kk_fc_y")
    __kk_fc_n=${#__kk_fc_s[@]}
    __kk_fc_r[__kk_fc_n-1]=""
    for (( __kk_fc_i = __kk_fc_n - 2; __kk_fc_i >= 0; __kk_fc_i-- )); do
        __kk_fc_r[__kk_fc_i]=${__kk_fc_s[__kk_fc_i+1]}${__kk_fc_r[__kk_fc_i+1]}
    done
    __kk_fc_d=${__kk_fc_s[0]} __kk_fc_l=${__kk_fc_s[0]}    # decided so far: rewritten / its print
    for (( __kk_fc_i = 1; __kk_fc_i < __kk_fc_n; __kk_fc_i++ )); do
        for __kk_fc_f in a e; do
            if [[ $__kk_fc_f == a ]]; then __kk_fc_f=$__kk_fc_a __kk_fc_y=$__kk_fc_q
            else __kk_fc_f=$__kk_fc_e __kk_fc_y=$__kk_fc_cr; fi
            if kk._fn_text_cr_try "$__kk_fc_d$__kk_fc_f${__kk_fc_s[__kk_fc_i]}${__kk_fc_r[__kk_fc_i]}" \
                                  "$__kk_fc_l$__kk_fc_y${__kk_fc_s[__kk_fc_i]}${__kk_fc_r[__kk_fc_i]}"; then
                __kk_fc_d+=$__kk_fc_f${__kk_fc_s[__kk_fc_i]}
                __kk_fc_l+=$__kk_fc_y${__kk_fc_s[__kk_fc_i]}
                continue 2
            fi
        done
        return 1
    done
    printf -v "$1" '%s' "$__kk_fc_h"$'\n'"$__kk_fc_d"
    return 0
}

# kk._fn_text_cr_try BODY REF — rc 0 when BODY (a `declare -f` text without
# its `NAME () ` line), eval'd as the function __kk_fc_probe, prints as REF.
# The probe is removed again.
kk._fn_text_cr_try() {   # BODY REF
    local __kk_fc_v=
    { eval "__kk_fc_probe () "$'\n'"$1"; } 2>/dev/null || { unset -f __kk_fc_probe; return 1; }
    kk._fn_text __kk_fc_probe __kk_fc_v || return 1
    unset -f __kk_fc_probe
    [[ $__kk_fc_v == "__kk_fc_probe () "$'\n'"$2" ]]
}

# Final form of a member body: the text as written, plus the func MARKER line
# `kk._return "$RESULT"` for a `function`. Result in METHOD_BODY (a local of its
# callers, kk._build_class_runtime and _defineMethodType: image F3).
#
# The marker (round 7, fv ledger K-2): up to round 6 that line was the func
# TRAILER — it ran as the body's last command, so an explicit `return` skipped
# it (the answer was lost), a failing last command was masked (rc 0) and a
# body ending with `kk._return V` printed V twice inside `$( )`. It stays in
# the stored TEXT (what subclasses copy, the serializer and the declarative
# tables read, .ckk caches dump) only to say "this body is a func": kk._body_fn
# cuts it off and marks the dispatcher's frame instead, and the dispatcher
# answers after the body however it ended (kk._fret, THE CORE). The static
# func path does the same (kk._build_class_runtime defines CLASS.__static_M
# without the line, kk._class_static_api gives that method the func
# dispatcher; .ckk format 7). A proc body whose text happens to end with that
# literal line is therefore a func too (the book, "What a func answers").
# __KK_FUNC_MARK is that suffix exactly (a newline, then the line); writers:
# here, endImplementation (`static func`); readers: kk._body_fn,
# kk._build_class_runtime, kk._class_static_api.
#
# Up to round 2 / R2_P8 this also rewrote the TEXT `$this.NAME` / `${this}.NAME`
# into `$__inst__.call NAME` for every method NAME of the class. That was a blind
# prefix substitution: it rewrote quoted data (`local s="$this.Home"` became
# `q.call Home`) and longer names (with a method `count`, `$this.counter` became
# `.call counter`; with a method `pa`, the `$this.parent go` that `inherited go`
# turns into became `.call parent go`) — finding K1. It is gone (DR1 as amended
# 2026-10-01): `$this.NAME` is now a plain call of the instance's own wrapper
# function (kk._exec, the defining class baked in at `.new`), which dispatches
# virtually as of `.new`. A 5th argument (the old methods-array name) is still
# accepted and ignored.
declare -g __KK_FUNC_MARK=$'\n''kk._return "$RESULT"'

# Field-free bodies (K-8, fv D21 §6 "K", owner 2026-11-19): a method body
# declared `nofields` is built WITHOUT the field binds (kk._body_fn leaves out
# the `local -n` line), so a call of it costs no ~2.8 us per bound name. The
# stored TEXT says so with this PREFIX line (a comment: harmless to a kklass
# that does not know it — that one binds as before), which travels like the
# func marker: subclasses copy it with the text, .ckk caches dump it and
# remake the function from it (no format change). Writers: the DSL modifier
# `nofields` (kklass_decl.sh: Pascal + declarative + .kkp), the token
# `nofields` of defineClass / kk._build_class_runtime, the 4th argument
# `nofields` of defineMethod / defineProcedure / defineFunction; a body whose
# text starts with the literal line is nofields too. Every build of such a
# body runs the check kk._nofields_check first. Instance methods only (a
# static method binds no instance field; a constructor is not marked).
declare -g __KK_NOFIELDS_MARK=$'# kk.nofields\n'

# kk._nofields_check CLASS METHOD BODY PROPS STATICS — the build-time check of
# a nofields body (K-8): rc 1 and ONE `Error:` line when BODY (its text without
# the marker) uses a name the class would bind — `state`, an instance property
# (field, computed or lazy; own or inherited: the array named PROPS) or a
# static property (the array named STATICS) — as a whole WORD: any run of
# identifier characters equal to the name that does not follow a `.`, so
# Name, $Name, ${Name…}, Name=, Name[…], (( Name )), local Name, unset Name
# are refused, while fv.app.Name / $this.Name (a function name, not a
# variable) are not. Textual on purpose: the name inside a comment or a
# string refuses too (reword it, or build the word: "Na""me"); a helper
# function that reads a field through bash's dynamic scope is NOT seen (the
# documented hole: under a nofields body it reads the caller's binding or
# nothing). The character classes list every character (no ranges: exact in
# every locale, as kk._new_define's guard). No fork.
kk._nofields_check() {   # CLASS METHOD BODY PROPS STATICS
    local __kk_nt=$3 __kk_nn __kk_nk __kk_nx __kk_ni=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_
    local -n __kk_nfp=$4 __kk_nfs=$5
    # the func marker is kklass's, not the author's
    if [ "${__kk_nt: -${#__KK_FUNC_MARK}}" = "$__KK_FUNC_MARK" ]; then __kk_nt=${__kk_nt:0:${#__kk_nt}-${#__KK_FUNC_MARK}}; fi
    __kk_nt=" $__kk_nt "
    for __kk_nn in state ${__kk_nfp[@]+"${__kk_nfp[@]}"} ${__kk_nfs[@]+"${__kk_nfs[@]}"}; do
        # (a plain substring test first: most names are not in the text at
        # all, and the bracket pattern is the expensive one)
        [[ $__kk_nt == *"$__kk_nn"* ]] || continue
        [[ $__kk_nt == *[!$__kk_ni.]"$__kk_nn"[!$__kk_ni]* ]] || continue
        if [[ $__kk_nn == state ]]; then __kk_nk="the instance data 'state'"
        else
            __kk_nk="the field '$__kk_nn'"
            for __kk_nx in ${__kk_nfs[@]+"${__kk_nfs[@]}"}; do
                [[ $__kk_nx != "$__kk_nn" ]] || __kk_nk="the static property '$__kk_nn'"
            done
        fi
        echo "Error: nofields method '$1.$2' names $__kk_nk of class '$1': a nofields body binds no fields (read it with \$this.F or a key built at run time, pass it to a helper, or drop nofields; a match in a comment or a string counts too: reword it)" >&2
        return 1
    done
    return 0
}

kk._processMethodBody() {
    local class_name="$1"
    local method_name="$2"
    local method_body="$3"
    local meth_type="${4:-method}"

    # For function type, append the func marker (see above; __KK_FUNC_MARK)
    if [[ "$meth_type" == "function" ]]; then
        method_body+=$__KK_FUNC_MARK
    fi
    
    METHOD_BODY="$method_body"
}

kk._class_derives_from() {
    local candidate_class="$1"
    local ancestor_class="$2"
    local parent_var=""

    if [[ -z "$candidate_class" || -z "$ancestor_class" ]]; then
        return 1
    fi

    if [[ "$candidate_class" == "$ancestor_class" ]]; then
        return 0
    fi

    parent_var="${candidate_class}_parent_class"
    while [[ -n "${!parent_var:-}" ]]; do
        if [[ "${!parent_var:-}" == "$ancestor_class" ]]; then
            return 0
        fi
        candidate_class="${!parent_var:-}"
        parent_var="${candidate_class}_parent_class"
    done

    return 1
}

# kk._is_ident NAME — the ONE identifier guard of the kklass entry paths
# (round 3 / P11, finding M3, decision DR9): kk.isAbstract, kk.derivesFrom,
# kk.decl._validate_ident (every class / member name of every builder), the
# generated CLASS.new under nocasematch (instance name) and loadObjects (class
# name). It replaced `[[ $x =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]`, which overwrote
# the caller's BASH_REMATCH on every call and, under nocasematch in a UTF-8
# locale, accepted ı / İ (an indirect expansion of those ABORTED the caller's
# command). Since round 4 / P12 (findings L1 + L2, decision DR13) it is
# DEFINED in kkore/klib.sh — sourced above, before anything here — and shared
# with kk._outName and kc.alias: ASCII ranges + a `*[![:ascii:]]*` guard,
# nocasematch switched off around the core, NO locale switch (P11's
# `local LC_ALL=C` cost ≈4.5× under a UTF-8 caller locale: kk.derivesFrom
# 70 -> 213 us). kklass exports nothing (round 5 / P13, DR15: a child shell loads
# kbool itself).

# kk.isAbstract CLASS — the public "would CLASS.new refuse?" predicate (round 2
# / R2_P9, finding K4, decision DR3; replaces reading ${CLASS}_class_abstract).
#   rc 0  CLASS is a built class that is still abstract (an abstract member is
#         unresolved) — CLASS.new refuses it;
#   rc 1  CLASS is a built, instantiable class — including one built directly
#         by kk._build_class_runtime, which never sets the flag;
#   rc 2  CLASS is not an identifier, was never declared, or is declared but
#         not finalized (endImplementation / build not run: no CLASS.new yet).
# "Built" = ${CLASS}_class_methods exists. Silent on every path and fork-free.
# The identifier check runs FIRST: an indirect expansion of a non-identifier
# is a fatal error that aborts the caller's whole top-level command. The check
# is kk._is_ident (P11/M3): locale-exact, BASH_REMATCH left alone.
kk.isAbstract() {
    case a in A) kk.decl._ncm_off kk.isAbstract "$@"; return ;; esac   # exact names under nocasematch (K3; `case` is the cheapest probe)
    kk._is_ident "${1:-}" || return 2
    if ! declare -p "${1}_class_methods" &>/dev/null; then
        # a lazy class is loaded first, silently (LAZY_PLAN H5)
        [[ -n ${_KKLASS_LAZY[*]+x} ]] && kk._lazy_need "$1" && declare -p "${1}_class_methods" &>/dev/null || return 2
    fi
    local __kk_ia="${1}_class_abstract"
    if [[ "${!__kk_ia:-}" == 1 ]]; then
        return 0
    fi
    return 1
}

# kk.derivesFrom CHILD ANCESTOR — the public form of kk._class_derives_from
# (R2_P9, DR3). rc 0 when CHILD is ANCESTOR or descends from it (the parent
# chain, ${CLASS}_parent_class), rc 1 when not — including a CHILD that was
# never declared — and rc 2 when either argument is not an identifier. The
# internal validates nothing: a non-identifier CHILD aborts the caller's
# command (`${!v}` on "a b_parent_class"), and two EQUAL non-identifiers
# answer 0. Reflexive, no existence check. Silent, fork-free; the identifier
# check is kk._is_ident (P11/M3), BASH_REMATCH is left alone.
kk.derivesFrom() {
    case a in A) kk.decl._ncm_off kk.derivesFrom "$@"; return ;; esac   # exact names under nocasematch (K3; `case` is the cheapest probe)
    kk._is_ident "${1:-}" && kk._is_ident "${2:-}" || return 2
    kk._class_derives_from "$1" "$2"
}

kk._warn_visibility() {
    local class_name="$1"
    local member_type="$2"
    local member_name="$3"
    local visibility_var="${class_name}_${member_type}_visibility"
    local owner_var="${class_name}_${member_type}_owner"
    local visibility="public"
    local owner_class="$class_name"
    local current_frame=""
    local current_class=""
    local warn_key=""

    if ! declare -p "$visibility_var" &>/dev/null; then
        return 0
    fi

    local -n visibility_ref="$visibility_var"
    visibility="${visibility_ref[$member_name]:-public}"
    if [[ "$visibility" == "public" || -z "$visibility" ]]; then
        return 0
    fi
    # the owner / caller class compares below are exact (K3): a non-public
    # access only, so a public call pays nothing for the guard
    case a in A) kk.decl._ncm_off kk._warn_visibility "$@"; return ;; esac

    if declare -p "$owner_var" &>/dev/null; then
        local -n owner_ref="$owner_var"
        owner_class="${owner_ref[$member_name]:-$class_name}"
    fi

    # straight from the frame arrays (K4, as kk._parent): no RESULT overwrite
    current_frame=${#__KLIB_FRAME_STACK[@]}
    if (( current_frame )); then
        current_frame=${__KLIB_FRAME_STACK[current_frame-1]-}
        [[ -z $current_frame ]] || current_class=${__KLIB_FRAME_CLASS[current_frame]-}
    fi

    case "$visibility" in
        private)
            if [[ "$current_class" == "$owner_class" ]]; then
                return 0
            fi
            ;;
        protected)
            if [[ "$current_class" == "$owner_class" ]] || kk._class_derives_from "$current_class" "$owner_class"; then
                return 0
            fi
            ;;
        *)
            return 0
            ;;
    esac

    declare -gA __KK_VIS_WARNED
    warn_key="${current_class:-external}:${owner_class}:${member_type}:${member_name}:${visibility}"
    if [[ -n "${__KK_VIS_WARNED[$warn_key]:-}" ]]; then
        return 0
    fi

    __KK_VIS_WARNED["$warn_key"]=1
    echo "[kk] warning: ${visibility} ${member_type%_*} '${owner_class}.${member_name}' accessed from '${current_class:-external}'" >&2
}

# Text of one per-instance method wrapper (template form, __INST__ placeholder).
# Shared by the class build and by defineMethod (F3) so the latter can find and
# replace the exact wrapper the build emitted. Result in METHOD_WRAPPER (a local
# of its callers, as METHOD_BODY).
kk._method_wrapper_text() {
    METHOD_WRAPPER=$'\n'"__INST__.$1() { kk._exec __INST__ $1 $2 \"\$@\"; }"
}

# Run a class's constructor body in the CURRENT frame (used by parent-constructor
# chaining). The body is looked up indirectly and eval'd — never embedded into a
# generated function, so a body containing quotes/semicolons is safe. Extra args
# become the constructor's positional parameters ($1, $2, ...).
kk._invoke_constructor() {
    local __kk_ctor_cls="$1"
    shift
    local __kk_ctor_var="${__kk_ctor_cls}_constructor_body"
    if [[ -n "${!__kk_ctor_var:-}" ]]; then
        eval "${!__kk_ctor_var:-}"
    fi
}

# ---------------------------------------------------------------------------
# Shared instance runtime (P4a). ONE copy per shell, not per instance: an
# instance is a data array, a class variable and one-line wrappers that call
# these with the instance name as the first argument. Before P4a every .new
# eval'd its own ~8 KB copy of all of this (dispatch, frames, accessors, find,
# call, parent, delete). Behaviour is unchanged; only the copies are gone.
# Every local here is __kk_-prefixed: a method body (its function, called by
# a dispatcher, K1/K3) sees the whole dynamic scope chain.

kk._property() {   # INST NAME [= VALUE]
    local -n __kk_d="${1}_data"
    if [[ "${3:-}" == "=" ]]; then
        __kk_d["$2"]="$4"
    else
        # printf, not echo -e: values are data and must round-trip verbatim.
        # `-`: a declared, never-assigned property reads "" under set -u too
        # (round 6 / P16, E3, DR22), as the serializers already do.
        printf '%s\n' "${__kk_d["$2"]-}"
    fi
}

# Visibility gate shared by the accessors: a class whose every member is public
# (<Class>_has_nonpublic=0, set at endImplementation) skips the check entirely.
# Unset flag (a class built outside the declarative path) = do the full check.
kk._prop_plain() {   # INST CLASS PROP [= VALUE]
    local __kk_np="${2}_has_nonpublic"
    [[ "${!__kk_np:-1}" == "0" ]] || kk._warn_visibility "$2" property "$3"
    local -n __kk_d="${1}_data"
    if [[ "${4:-}" == "=" ]]; then
        __kk_d["$3"]="$5"
    else
        printf '%s\n' "${__kk_d["$3"]-}"    # `-`: set -u safe (DR22)
    fi
}

kk._prop_computed() {   # INST CLASS PROP GETTER SETTER [= VALUE]
    local __kk_np="${2}_has_nonpublic"
    [[ "${!__kk_np:-1}" == "0" ]] || kk._warn_visibility "$2" property "$3"
    local __kk_inst="$1" __kk_prop="$3" __kk_getter="$4" __kk_setter="$5"
    if [[ "${6:-}" == "=" ]]; then
        if [[ -n "$__kk_setter" ]]; then
            kk._call "$__kk_inst" "$__kk_setter" "$7"
        else
            kk._property "$__kk_inst" "$__kk_prop" = "$7"
        fi
        return
    fi
    if [[ -z "$__kk_getter" ]]; then
        kk._property "$__kk_inst" "$__kk_prop"
        return
    fi
    # D1 (amended): a computed property follows the kk._return contract every
    # kcl unit relies on: a DIRECT read is silent and sets RESULT, a
    # $(obj.prop) capture prints the value exactly once. The getter chain runs
    # silent so no inner kk._return echoes; the single echo happens here, only
    # in a subshell and only if the caller was not already silent.
    local __kk_outer_silent="${__kk_return_silent:-0}"
    local __kk_return_silent=1
    # The getter's status is the answer of an rc-predicate property; keep it,
    # but still print the value under $( ) on a non-zero status (P6-F1).
    local __kk_grc=0
    kk._call "$__kk_inst" "$__kk_getter" || __kk_grc=$?
    if (( BASH_SUBSHELL > 0 )) && [[ "$__kk_outer_silent" != "1" ]]; then
        printf '%s' "$RESULT"
    fi
    return "$__kk_grc"
}

kk._prop_lazy() {   # INST CLASS PROP INIT SETTER [= VALUE]
    local __kk_np="${2}_has_nonpublic"
    [[ "${!__kk_np:-1}" == "0" ]] || kk._warn_visibility "$2" property "$3"
    local __kk_inst="$1" __kk_prop="$3" __kk_init="$4" __kk_setter="$5"
    if [[ "${6:-}" == "=" ]]; then
        if [[ -n "$__kk_setter" ]]; then
            kk._call "$__kk_inst" "$__kk_setter" "$7"
        else
            kk._property "$__kk_inst" "$__kk_prop" = "$7"
        fi
        return
    fi
    local __kk_lv="${__kk_inst}_lazy_${__kk_prop}"
    if [[ ! -v "$__kk_lv" ]]; then
        local __kk_val
        __kk_val="$("${__kk_inst}.${__kk_init}")"
        declare -g "${__kk_lv}=${__kk_val}"
    fi
    printf '%s\n' "${!__kk_lv:-}"
}

# kk.frameReset — for an EXIT handler (round 6 / P16, finding E2, DR21). When
# the shell exits through `set -e` inside a method body, bash unwinds the
# body's locals but not kklass's frame stack (kk._invoke's pop never runs):
# the EXIT trap then sees a STALE frame (a private method called from the
# handler is not reported, the frames continue at 1) and localvar_unset still
# on (an `unset` in the handler's code hides instead of revealing). The first
# command of such a handler: `kk.frameReset`. It clears the three frame arrays
# and turns localvar_unset off when the outermost kk._invoke turned it on
# (__KK_LVU_OWN; a caller that had it on keeps it). A no-op (rc 0) when the
# stack is empty or a body is still live in the dynamic scope (an explicit
# `exit` in a body, a `set -u` abort and every call from a body run the trap
# INSIDE that body: its frame is not stale). FUNCNAME keeps listing the dead
# chain (bash's own). Not on the call hot path.
kk.frameReset() {
    (( ${#__KLIB_FRAME_STACK[@]} )) || return 0
    [[ -R __kk_props ]] && return 0
    __KLIB_FRAME_STACK=() __KLIB_FRAME_INSTANCE=() __KLIB_FRAME_CLASS=()
    if [[ -n ${__KK_LVU_OWN-} ]]; then
        shopt -u localvar_unset
        __KK_LVU_OWN=
    fi
    return 0
}
# the owner flag is this shell's (R14): a value from the environment is dropped
unset __KK_LVU_OWN
declare -g __KK_LVU_OWN=

# The caller table of a capturing static dispatcher (P15, see
# kk._class_static_api): no instance properties; it stays empty.
declare -ga __kk_k2_none=()

# The bind template of an instance without a class (its `_class` variable is
# gone: deleted while a body of it still runs): `state` only, as before K2.
# The template must never be unset or empty: "${a[@]//@/x}" of an unset array
# is an unbound-variable error under `set -u` on bash 5.1.
declare -ga __kk_nocls_class_binds=('state=@_data')

# kk._class_binds_build CLASS — write ${CLASS}_class_binds from the class's
# property tables (kk._build_class_runtime, right after it wrote them; and
# the call path (kk._binds_repair) for a class that has tables but no template: a cache from
# before uses U2b, sourced directly, skips the format check — without the
# template every body of it would bind nothing; K2 critic finding 1).
kk._class_binds_build() {   # CLASS
    local __kk_c="$1" __kk_x
    local -n __kk_bp="${__kk_c}_class_properties" __kk_bs="${__kk_c}_class_static_properties" \
        __kk_bo="${__kk_c}_class_static_property_owner"
    local -a __kk_b=('state=@_data')
    for __kk_x in "${__kk_bp[@]}"; do __kk_b+=("$__kk_x=@_data[$__kk_x]"); done
    for __kk_x in "${__kk_bs[@]}"; do __kk_b+=("$__kk_x=${__kk_bo[$__kk_x]:-$__kk_c}_static_$__kk_x"); done
    eval "declare -ga ${__kk_c}_class_binds=(\"\${__kk_b[@]}\")"
}

# Method bodies are functions (perf round K1). Each body is defined ONCE, when
# it is stored, as a function the dispatchers call (K3) — before
# K1 it ran `eval "$body"` and bash parsed the text on every call:
#   __kkm.OWNER.METHOD   an instance method body, per DEFINING class (the class
#                        the per-instance wrapper and the method cache name; a
#                        subclass's copy of an inherited body gets no function)
#   __kkc.CLASS          a constructor body
# `.` cannot occur in a class or method name, so the names cannot collide with
# each other, with OWNER_method_body_METHOD-style names containing `__`, or with
# a Pascal-DSL source function OWNER.METHOD. The text variables
# (OWNER_method_body_METHOD, CLASS_constructor_body) stay: they are what the
# dispatchers test for existence, what subclasses copy, what the declarative
# tables, the serializer, kcl tests and the parent-constructor chaining
# (kk._invoke_constructor, still an eval: it runs in the child's frame) read.
# Writers: kk._build_class_runtime (own methods + the constructor; and an
# ancestor from a cache older than uses U2b, kk._body_fns_old), defineMethod,
# the Pascal `build` (a constructor inherited from the parent), a compiled
# cache (.ckk format 6: one `kk._body_fns_for CLASS` after the class's dumped
# variables — the functions are made again from the exactly dumped texts in
# the LOADING shell, never dumped as `declare -f` text, so a cache behaves
# like a source build there: bash 5.1 prints `>&"$fd"` as `&> "$fd"`, and a
# body that only parses with extglob on gets the eval fallback below), and
# kk._body_fns_sync (an instance class without a bind template).
# kk.class --forget deletes nothing (the class and its instances keep working
# until a rebuild), so it keeps them too; a rebuild redefines them.
#
# kk._body_fn FN BODY — define FN as BODY with the binding prologue in FRONT:
# the property / static-property / state namerefs are bound by the body
# function itself (one `local -n +x` from the class template, K2), so they
# live in the SAME scope as the body's own code, as they did around the eval —
# `local Count=5` / `local Count` / `local S` / `local state` / `unset Count`
# for a bound name keep their exact pre-K1 meaning (a bash `local` of a name
# bound in the same scope acts on the nameref or its target; one scope deeper
# it would create a plain shadow). allexport is turned back on right after
# the binds, as before (see THE CORE above kk._invoke). Reads __kk_binds,
# this and __kk_ax of the dispatcher's frame through dynamic scope (`this`,
# not a private copy, since K3: the prologue runs before any body code, so it
# is always the dispatcher's own `this` — one local fewer per call).
# The text is PARSED here, when the class is built (before K1: at every call).
# The definition is wrapped in `if :; then … fi`: bash parses that compound
# command whole before it runs any of it, so a body that does not parse —
# also one with an unmatched `}` — defines nothing and runs nothing here. Such
# a body (and one that only parses in another shell state, e.g. extglob
# patterns with extglob off at build time) falls back to a function that
# evals the stored text at every call: exactly the pre-K1 behaviour, error
# messages included. Not detected (documented in the book): text that closes
# the function early with a MATCHED `}` … `{` runs its middle part here, at
# build, and the method keeps only what precedes the `}`; an alias defined
# after the build does not expand in the body; a body with extglob syntax
# built with extglob on runs (without matching) when called with it off.
# No fork, no `$( )` (round 5 builds).
# A FUNC (round 7, fv ledger K-2): a text ending with the func marker
# (__KK_FUNC_MARK, kk._processMethodBody) is defined WITHOUT that line, and
# the prologue marks the frame instead: `(( __kk_return_set = 2, __kk_ax ))`
# writes the dispatcher's local __kk_return_set through dynamic scope (each
# dispatcher frame has its own: nesting and recursion keep apart), merged
# into the allexport restore so it is one command, and run while allexport
# is still off, so it is never exported. THE CORE's tail then sees 2 = "a func
# that did not call kk._return" and answers (kk._fret); an explicit
# kk._return in the body writes 1 over it, as before. The match is the exact
# suffix, compared by its last ${#__KK_FUNC_MARK} characters with `[ = ]`
# (case-sensitive even under nocasematch; a `%` strip would scan a long text
# that does not end with it in quadratic time); the eval fallback gets the
# same prologue.
# A NOFIELDS body (K-8): a text starting with the nofields marker
# (__KK_NOFIELDS_MARK) is defined without that line AND without the bind
# line: its prologue is the allexport restore alone (with the func mark for a
# func). Compared by its first ${#__KK_NOFIELDS_MARK} characters with `[ = ]`,
# like the func marker. this / RESULT / kk._return / inherited / the
# dispatcher's isolation shadow are the dispatcher's: unchanged.
kk._body_fn() {   # FN BODY
    local __kk_bt=$2 __kk_bm='(( __kk_ax )) || set -a' __kk_bb='local -n +x "${__kk_binds[@]//@/$this}"'
    # (a constructor is never nofields: a marker line in its text stays a comment)
    if [ "${2:0:${#__KK_NOFIELDS_MARK}}" = "$__KK_NOFIELDS_MARK" ] && ! [ "${1:0:6}" = __kkc. ]; then
        __kk_bt=${2:${#__KK_NOFIELDS_MARK}} __kk_bb=
    fi
    if [ "${__kk_bt: -${#__KK_FUNC_MARK}}" = "$__KK_FUNC_MARK" ]; then
        __kk_bt=${__kk_bt:0:${#__kk_bt}-${#__KK_FUNC_MARK}} __kk_bm='(( __kk_return_set = 2, __kk_ax )) || set -a'
    fi
    { eval "if :; then $1() {
$__kk_bb
$__kk_bm
$__kk_bt
}
fi"; } 2>/dev/null && return 0
    local __kk_bq
    printf -v __kk_bq '%q' "$__kk_bt"
    eval "$1() {
$__kk_bb
$__kk_bm
eval $__kk_bq
}"
}

# The "function" of a method whose body variable was unset after the method
# cache resolved it (kk._call, kk._parent): an empty body, rc 0, as before K1.
kk._body_none() {
    (( __kk_ax )) || set -a
}

# kk._body_fns_for CLASS [missing] — define the body functions of the methods
# CLASS DEFINES (its owner table names CLASS; a class without that table owns
# all of its methods) and of its constructor, from the text variables. With a
# 2nd argument only the missing ones (one `declare -F` each). A compiled cache
# calls it once per class after the class's variables (format 6).
kk._body_fns_for() {   # CLASS [missing]
    local __kk_c="$1" __kk_m __kk_v __kk_ot="${1}_class_method_owner"
    local -n __kk_sm="${__kk_c}_class_methods" __kk_so="$__kk_ot"
    # no owner table (very old): never subscript a missing table with a
    # method name (it would be evaluated as arithmetic)
    [[ ${__kk_so@a} == *A* ]] || __kk_ot=""
    for __kk_m in ${__kk_sm[@]+"${__kk_sm[@]}"}; do
        [[ -z $__kk_ot || ${__kk_so[$__kk_m]:-$__kk_c} == "$__kk_c" ]] || continue
        __kk_v="${__kk_c}_method_body_${__kk_m}"
        [[ -n ${!__kk_v+x} ]] || continue
        [[ -z ${2-} ]] || ! declare -F "__kkm.$__kk_c.$__kk_m" >/dev/null || continue
        kk._body_fn "__kkm.$__kk_c.$__kk_m" "${!__kk_v}"
    done
    __kk_v="${__kk_c}_constructor_body"
    if [[ -n ${!__kk_v:-} ]] && { [[ -z ${2-} ]] || ! declare -F "__kkc.$__kk_c" >/dev/null; }; then
        kk._body_fn "__kkc.$__kk_c" "${!__kk_v}"
    fi
    return 0
}

# kk._body_fns_sync CLASS — CLASS and each ancestor: the missing body
# functions (kk._body_fns_for … missing). For an instance class without a bind
# template (kk._binds_repair): a cache older than uses U2b sourced directly
# loads no functions. Rare path.
kk._body_fns_sync() {   # CLASS
    local __kk_c="$1" __kk_pv __kk_n=0
    while [[ -n $__kk_c ]] && (( __kk_n++ < 256 )); do
        kk._body_fns_for "$__kk_c" missing
        __kk_pv="${__kk_c}_parent_class"
        __kk_c=${!__kk_pv:-}
    done
    return 0
}

# kk._body_fns_old CLASS — kk._build_class_runtime, before it copies from the
# parent CLASS: every ancestor that is built (has a method table) but has no
# bind template — a class from a cache older than uses U2b — gets its
# template and its missing body functions now, so a subclass built from source
# can run the inherited bodies (the call path repairs only the INSTANCE's
# class, kk._binds_repair). One test per ancestor per build.
kk._body_fns_old() {   # CLASS
    local __kk_c="$1" __kk_v __kk_n=0
    while [[ -n $__kk_c ]] && (( __kk_n++ < 256 )); do
        __kk_v="${__kk_c}_class_binds[0]"
        if [[ -z ${!__kk_v+x} ]] && declare -p "${__kk_c}_class_methods" &>/dev/null; then
            kk._class_binds_build "$__kk_c"
            kk._body_fns_for "$__kk_c" missing
        fi
        __kk_v="${__kk_c}_parent_class"
        __kk_c=${!__kk_v:-}
    done
    return 0
}

# ---------------------------------------------------------------------------
# The method call path (perf round K3). A call runs in three bash functions:
# the per-instance wrapper `INST.M() { kk._exec INST M OWNER "$@"; }`, ONE
# dispatcher, and the body function FN (__kkm.OWNER.METHOD / __kkc.CLASS made
# by kk._body_fn, K1; kk._body_none). The dispatchers:
#   kk._exec     the wrappers, i.e. `obj.M` and `$this.M` (OWNER baked in)
#   kk._parent   `inherited M` / `$this.parent M`
#   kk._invoke   for kk._call (`.call`, computed properties, destructors) and
#                kk._constructor_exec, which resolve the body first
# Before K3 every dispatcher called kk._invoke, which called the trampoline
# kk._run_frame_body, which called FN: two more function calls per call. bash
# copies a function's command tree on every call, so the LENGTH of these
# dispatchers is time too: each rare branch (an error, a cache miss, a class
# without bind template) is a helper called only when it is needed.
#
# THE CORE is the same lines in kk._invoke, kk._exec and kk._parent, from the
# isolation shadow to the `return` (test 150 K3.1 compares the three copies).
# ACTIVE below = the class that OWNS the body ($2 in kk._invoke, $3 in
# kk._exec, $__kk_ac in kk._parent); INST = $1. Keep the copies in step.
#
#  * Scope isolation (round 5 / P15, K2, DR16a). The CALLER's property and
#    static-property names — its frame's __kk_props/__kk_sprops namerefs, seen
#    here through dynamic scope — become plain unset locals of the dispatcher
#    (`__kk_shd` keeps the list from ever being a bare `local`), one scope
#    ABOVE the callee's own binds, which FN's prologue makes in FN's scope
#    over them (in FN's scope a shadow would collide with its `local -n
#    state`, test 066). So a callee body neither reads nor writes a name it
#    does not bind itself. The shadow is read BEFORE this frame declares its
#    own __kk_props. No shadow when the callee rebinds every caller name anyway:
#      - the caller's table is the one of ACTIVE (the callee instance is that
#        class or a subclass: same class, $this.m, another instance of it);
#      - the callee is the caller's OWN instance (__kk_self, declared only by
#        the dispatchers and shadowed empty by every static dispatcher — not
#        `this`, which a helper's `local this=$1` re-declares, review round 2
#        N1): an inherited body on it, $this.m of a parent's method,
#        `inherited X` (review F5).
#    Both comparisons fold case under the caller's nocasematch (review F1:
#    case-twin classes Foo / foo and instances are legal, K3 of round 5), so
#    with nocasematch on (`a == A`) neither skips: the shadow is always
#    correct, only slower. At the top level `-R __kk_props` is the whole cost.
#  * The frame's context: this / __inst__ / __class__ (+x, see below),
#    __kk_self, and the namerefs __kk_props / __kk_sprops (the instance
#    class's tables: the isolation above, the static dispatchers' shadow and
#    kk.frameReset read them through dynamic scope) and __kk_binds (the bind
#    template FN's prologue expands, K2: ${CLASS}_class_binds, an instance
#    without class -> __kk_nocls_class_binds). No template = a class from a
#    cache that skips the format check (before uses U2b): it has neither the
#    template nor its body functions (K1) — kk._binds_repair makes both, once.
#  * RESULT protocol: the caller's RESULT is saved (__kk_caller_result,
#    __kk_return_set=0) and the one `case` after the body decides on
#    __kk_return_set, which the body writes in this frame through dynamic
#    scope: 0 = a proc (or a constructor) that did not call kk._return: the
#    caller's RESULT is restored; 1 = kk._return ran: its value
#    (__kk_return_value) is the answer, also with rc != 0 (`kk._return V;
#    return N`); 2 = a FUNC that did not call kk._return (its body function's
#    prologue wrote 2, kk._body_fn): kk._fret — rc 0 answers with RESULT as
#    the body left it (printed once inside `$( )` unless silent), rc != 0
#    restores the caller's RESULT (round 7, fv ledger K-2, rule S2).
#  * `unset` isolation (P15 review F3, owner 2026-10-17): bash's `unset` of a
#    local of a PREVIOUS scope removes it, so a callee's `unset y` dropped the
#    shadow above and the next `y` reached the caller's nameref (unset+assign
#    wrote the caller's property, a double unset destroyed it). With
#    localvar_unset such an unset only marks the shadow unset. The OUTERMOST
#    call (empty frame stack) turns it on when it is off and turns it off
#    again after the body; every nested body, every static and every plain
#    function called from them runs with it on. A caller that has it on keeps
#    it (bash >= 5.0 has the option; kklass needs 5.1+ anyway: SRANDOM).
#    __KK_LVU_OWN (round 6 / P16, DR21) is set while the outermost call holds
#    the option it turned on: the restore after the body and kk.frameReset
#    (a `set -e` exit inside a body skips the restore; the EXIT handler calls
#    it) turn it off only then. Its value is the owner's call depth
#    (${#FUNCNAME[@]}): a method called between the toggle and the frame push
#    (a DEBUG trap under set -T, a signal trap) also sees an empty frame stack,
#    but at another depth, so it leaves the outer call's option alone (K3
#    critic finding; before K3 a per-call local flag did this).
#  * The frame push/pop is kv.framePush/kv.framePop inlined (P4b): the same
#    three kkore arrays, kept dense, so kv.frameCurrent / kv.frameClass see
#    exactly the same stack (kk._parent and kk._warn_visibility read the arrays
#    directly, K4).
#  * FN runs the body: a `return N` in it returns from FN to here, so the
#    frame is always popped, the answer step above always runs, and the
#    dispatcher's status is FN's (the status is kept in __kk_cv, a scratch the
#    core no longer needs; kk._fret reads it). FN adds one frame
#    to FUNCNAME / caller (owner decision D2): FUNCNAME[1] in a body is the
#    dispatcher.
#  * allexport (`set -a`): every bind is `local -n +x` / `local +x` (round 6 /
#    P16, E1, DR20 a, review F2): bash gives a new local the EXPORT attribute
#    of the visible variable of the same name, and an exported nameref exports
#    its TARGET NAME — without +x a child of the body got
#    `MYENV=inst_data[MYENV]` for an exported MYENV the property hides,
#    `state=inst_data`, `this=inst`. With +x a child sees the global value.
#    `set -a` would export every bind anyway, and kklass's private locals with
#    them (review F1, critic r6b): the four dispatchers (kk._exec, kk._call,
#    kk._parent, kk._constructor_exec) start with `[[ $- == *a* ]] && set +a`
#    and keep the status in their first local (`__kk_ax=$?`, 0 = it was on;
#    every early return turns it back on: kk._call_fail); FN's prologue turns
#    it back on right after the binds, before the body, so the body runs with
#    the caller's allexport.

# kk._call_fail MESSAGE — a not-found exit of a dispatcher (rare path): the
# message on stderr, allexport back on when the dispatcher turned it off (its
# __kk_ax, dynamic scope), rc 1.
kk._call_fail() {
    echo "$1" >&2
    (( __kk_ax )) || set -a
    return 1
}

# kk._binds_repair CLASS — the core met an instance class without bind
# template (see THE CORE): make the template and the missing body functions.
kk._binds_repair() {
    kk._class_binds_build "$1"
    kk._body_fns_sync "$1"
}

# kk._invoke INST ACTIVE_CLASS FN ARGS... — THE CORE around the body function
# FN (a function NAME: __kkm.OWNER.METHOD, __kkc.CLASS, kk._body_none, never
# body text) of a body owned by ACTIVE_CLASS, on INST.
kk._invoke() {   # INST ACTIVE_CLASS FN ARGS...
    local __kk_cv
    [[ -R __kk_props && ( ${!__kk_props} != "$2_class_properties" || a == A ) && ( ${__kk_self-} != "$1" || a == A ) ]] \
        && local __kk_shd "${__kk_props[@]}" "${__kk_sprops[@]}"
    __kk_cv=$1_class
    __kk_cv=${!__kk_cv:-}
    local +x __class__=$2 __kk_self=$1 this=$1 __inst__=$1 __kk_caller_result=$RESULT __kk_return_set=0 __kk_return_value= __kk_frame_id=${#__KLIB_FRAME_STACK[@]}
    local -n __kk_props=${__kk_cv}_class_properties __kk_sprops=${__kk_cv}_class_static_properties __kk_binds=${__kk_cv:-__kk_nocls}_class_binds
    [[ -n ${__kk_binds[0]+x} ]] || kk._binds_repair "$__kk_cv"
    (( __kk_frame_id )) || [[ :$BASHOPTS: == *:localvar_unset:* ]] || { shopt -s localvar_unset; __KK_LVU_OWN=${#FUNCNAME[@]}; }
    __KLIB_FRAME_STACK[__kk_frame_id]=$__kk_frame_id __KLIB_FRAME_INSTANCE[__kk_frame_id]=$1 __KLIB_FRAME_CLASS[__kk_frame_id]=$2
    "$3" "${@:4}"
    __kk_cv=$?
    (( __kk_frame_id )) || [[ $__KK_LVU_OWN != "${#FUNCNAME[@]}" ]] || { shopt -u localvar_unset; __KK_LVU_OWN=; }
    unset '__KLIB_FRAME_STACK[$__kk_frame_id]' '__KLIB_FRAME_INSTANCE[$__kk_frame_id]' '__KLIB_FRAME_CLASS[$__kk_frame_id]'
    case $__kk_return_set in 0) RESULT=$__kk_caller_result ;; 1) RESULT=$__kk_return_value ;; *) kk._fret ;; esac
    return "$__kk_cv"
}

# Static dispatch used by the per-instance method wrappers: the wrapper names
# the DEFINING class (owner) of the method, so `inherited`/.parent inside the
# body walks up from where the body was defined (Pascal semantics). This is
# also what `$this.NAME` inside a body runs (R2_P8: the body text is no longer
# rewritten into `.call NAME`), so a call is virtual as of `.new`.
# SET-ness of the body variable, not emptiness (R2_P8, divergence c): an empty
# body is a valid no-op and runs silently with rc 0, exactly as `.call` runs
# it. The body variable says whether the method exists; its function runs it
# (K1). Then THE CORE (ACTIVE = OWNER), inline (K3).
kk._exec() {   # INST METHOD OWNER ARGS...
    [[ $- == *a* ]] && set +a
    local __kk_ax=$? __kk_cv=$3_method_body_$2
    [[ -n ${!__kk_cv+x} ]] || { kk._call_fail "Error: Method '$2' not found in class '$3'"; return; }
    __kk_cv=$3_has_nonpublic
    [[ ${!__kk_cv:-1} == 0 ]] || kk._warn_visibility "$3" method "$2"
    [[ -R __kk_props && ( ${!__kk_props} != "$3_class_properties" || a == A ) && ( ${__kk_self-} != "$1" || a == A ) ]] \
        && local __kk_shd "${__kk_props[@]}" "${__kk_sprops[@]}"
    __kk_cv=$1_class
    __kk_cv=${!__kk_cv:-}
    local +x __class__=$3 __kk_self=$1 this=$1 __inst__=$1 __kk_caller_result=$RESULT __kk_return_set=0 __kk_return_value= __kk_frame_id=${#__KLIB_FRAME_STACK[@]}
    local -n __kk_props=${__kk_cv}_class_properties __kk_sprops=${__kk_cv}_class_static_properties __kk_binds=${__kk_cv:-__kk_nocls}_class_binds
    [[ -n ${__kk_binds[0]+x} ]] || kk._binds_repair "$__kk_cv"
    (( __kk_frame_id )) || [[ :$BASHOPTS: == *:localvar_unset:* ]] || { shopt -s localvar_unset; __KK_LVU_OWN=${#FUNCNAME[@]}; }
    __KLIB_FRAME_STACK[__kk_frame_id]=$__kk_frame_id __KLIB_FRAME_INSTANCE[__kk_frame_id]=$1 __KLIB_FRAME_CLASS[__kk_frame_id]=$3
    "__kkm.$3.$2" "${@:4}"
    __kk_cv=$?
    (( __kk_frame_id )) || [[ $__KK_LVU_OWN != "${#FUNCNAME[@]}" ]] || { shopt -u localvar_unset; __KK_LVU_OWN=; }
    unset '__KLIB_FRAME_STACK[$__kk_frame_id]' '__KLIB_FRAME_INSTANCE[$__kk_frame_id]' '__KLIB_FRAME_CLASS[$__kk_frame_id]'
    case $__kk_return_set in 0) RESULT=$__kk_caller_result ;; 1) RESULT=$__kk_return_value ;; *) kk._fret ;; esac
    return "$__kk_cv"
}

# Find the first class in the chain starting at SEARCH_CLASS that holds a body
# for METHOD. Result in __kk_find_class (empty = not found), no fork.
kk._find_method() {   # METHOD SEARCH_CLASS
    local __kk_m="$1" __kk_cls="$2"
    local __kk_bv="${__kk_cls}_method_body_${__kk_m}"
    __kk_find_class=""
    if [[ -n "${!__kk_bv:-}" ]]; then
        __kk_find_class="$__kk_cls"
        return 0
    fi
    local __kk_pv="${__kk_cls}_parent_class"
    local __kk_parent="${!__kk_pv:-}"
    while [[ -n "$__kk_parent" ]]; do
        __kk_bv="${__kk_parent}_method_body_${__kk_m}"
        if [[ -n "${!__kk_bv:-}" ]]; then
            __kk_find_class="$__kk_parent"
            return 0
        fi
        __kk_pv="${__kk_parent}_parent_class"
        __kk_parent="${!__kk_pv:-}"
    done
    return 1
}

# VIRTUAL dispatch (Pascal semantics): resolve from the own class of the
# instance so subclass overrides win even from inside an inherited body; the
# resolved class is mapped to the DEFINING class so nested `inherited`
# continues from the right level.
kk._call() {   # INST METHOD ARGS...
    [[ $- == *a* ]] && set +a          # set -a: see THE CORE above kk._invoke
    local __kk_ax=$? __kk_inst="$1" __kk_m="$2"
    shift 2
    local __kk_cv="${__kk_inst}_class"
    local __kk_search="${!__kk_cv:-}"

    local __kk_cache_cell="${__kk_search}_method_cache[${__kk_m}]"
    local __kk_found="${!__kk_cache_cell:-}"
    if [[ -z "$__kk_found" ]]; then
        kk._find_method "$__kk_m" "$__kk_search"
        __kk_found="$__kk_find_class"
        if [[ -z "$__kk_found" ]]; then
            kk._call_fail "Error: Method '$__kk_m' not found in class hierarchy"
            return
        fi
        local __kk_ov="${__kk_found}_class_method_owner[${__kk_m}]"
        [[ -n "${!__kk_ov:-}" ]] && __kk_found="${!__kk_ov:-}"
        local -n __kk_cache="${__kk_search}_method_cache"
        __kk_cache["$__kk_m"]="$__kk_found"
    fi

    # an unset body variable (resolved from the cache) runs as an empty body,
    # as before K1 (kk._body_none), never a stale function
    local __kk_bv="${__kk_found}_method_body_${__kk_m}" __kk_fn="__kkm.$__kk_found.$__kk_m"
    [[ -n ${!__kk_bv+x} ]] || __kk_fn=kk._body_none
    local __kk_np="${__kk_found}_has_nonpublic"
    [[ "${!__kk_np:-1}" == "0" ]] || kk._warn_visibility "$__kk_found" method "$__kk_m"
    kk._invoke "$__kk_inst" "$__kk_found" "$__kk_fn" "$@"
}

# `inherited` / $this.parent: STATIC resolution from the parent of the class
# that owns the CURRENTLY RUNNING body (frame class), not of the instance —
# outside any frame, the instance's class. The frame class is read straight
# from the arrays the core writes (K4): kv.frameCurrent/kv.frameClass cost
# ~60 us here and overwrote RESULT, so the parent body saw the frame's class
# name as its caller's RESULT. __kk_return_silent: internal dispatch (see
# kk._call), the parent body's answer (kk._return / kk._fret) lands in RESULT,
# no echo; its rc comes back too, so a bare last `inherited M` in a func
# passes both (round 7, K-2). The
# answer is cached per class under the key CLASS_parent_METHOD (a miss:
# kk._parent_find). An unset body variable runs as an empty body (as in
# kk._call). Then THE CORE (ACTIVE = the defining class of the parent body,
# __kk_ac), inline (K3).
kk._parent() {   # INST METHOD ARGS...
    [[ $- == *a* ]] && set +a
    local __kk_ax=$? __kk_return_silent=1 __kk_cv=$1_class __kk_ac __kk_fn=${#__KLIB_FRAME_STACK[@]}
    (( __kk_fn )) && __kk_fn=${__KLIB_FRAME_STACK[__kk_fn-1]-} && [[ -n $__kk_fn ]] \
        && __kk_ac=${__KLIB_FRAME_CLASS[__kk_fn]-} || __kk_ac=${!__kk_cv:-}
    __kk_fn=${__kk_ac}_parent_class
    [[ -n ${!__kk_fn:-} ]] || { kk._call_fail "Error: No parent class for '${__kk_ac}'"; return; }
    __kk_fn=${__kk_ac}_method_cache[${__kk_ac}_parent_$2]
    __kk_fn=${!__kk_fn:-}
    if [[ -z $__kk_fn ]]; then kk._parent_find "$2"; [[ -n $__kk_fn ]] || return 1; fi
    __kk_ac=$__kk_fn
    __kk_fn=${__kk_ac}_method_body_$2
    [[ -n ${!__kk_fn+x} ]] && __kk_fn=__kkm.$__kk_ac.$2 || __kk_fn=kk._body_none
    __kk_cv=${__kk_ac}_has_nonpublic
    [[ ${!__kk_cv:-1} == 0 ]] || kk._warn_visibility "$__kk_ac" method "$2"
    [[ -R __kk_props && ( ${!__kk_props} != "${__kk_ac}_class_properties" || a == A ) && ( ${__kk_self-} != "$1" || a == A ) ]] \
        && local __kk_shd "${__kk_props[@]}" "${__kk_sprops[@]}"
    __kk_cv=$1_class
    __kk_cv=${!__kk_cv:-}
    local +x __class__=$__kk_ac __kk_self=$1 this=$1 __inst__=$1 __kk_caller_result=$RESULT __kk_return_set=0 __kk_return_value= __kk_frame_id=${#__KLIB_FRAME_STACK[@]}
    local -n __kk_props=${__kk_cv}_class_properties __kk_sprops=${__kk_cv}_class_static_properties __kk_binds=${__kk_cv:-__kk_nocls}_class_binds
    [[ -n ${__kk_binds[0]+x} ]] || kk._binds_repair "$__kk_cv"
    (( __kk_frame_id )) || [[ :$BASHOPTS: == *:localvar_unset:* ]] || { shopt -s localvar_unset; __KK_LVU_OWN=${#FUNCNAME[@]}; }
    __KLIB_FRAME_STACK[__kk_frame_id]=$__kk_frame_id __KLIB_FRAME_INSTANCE[__kk_frame_id]=$1 __KLIB_FRAME_CLASS[__kk_frame_id]=$__kk_ac
    "$__kk_fn" "${@:3}"
    __kk_cv=$?
    (( __kk_frame_id )) || [[ $__KK_LVU_OWN != "${#FUNCNAME[@]}" ]] || { shopt -u localvar_unset; __KK_LVU_OWN=; }
    unset '__KLIB_FRAME_STACK[$__kk_frame_id]' '__KLIB_FRAME_INSTANCE[$__kk_frame_id]' '__KLIB_FRAME_CLASS[$__kk_frame_id]'
    case $__kk_return_set in 0) RESULT=$__kk_caller_result ;; 1) RESULT=$__kk_return_value ;; *) kk._fret ;; esac
    return "$__kk_cv"
}

# kk._parent_find METHOD — a miss of kk._parent's cache (rare path): the
# class that holds the parent body, from the parent of kk._parent's __kk_ac,
# mapped to its DEFINING class, into kk._parent's __kk_fn and the cache;
# rc 1 + message when there is none.
kk._parent_find() {   # METHOD
    local __kk_pv=${__kk_ac}_parent_class
    kk._find_method "$1" "${!__kk_pv}"
    [[ -n $__kk_find_class ]] || { kk._call_fail "Error: Parent method '$1' not found"; return; }
    __kk_fn=$__kk_find_class
    __kk_pv="${__kk_fn}_class_method_owner[$1]"
    [[ -n ${!__kk_pv:-} ]] && __kk_fn=${!__kk_pv}
    local -n __kk_cache="${__kk_ac}_method_cache"
    __kk_cache["${__kk_ac}_parent_$1"]=$__kk_fn
}

# Run the class constructor body (if any) in a frame of CLASS: its function
# __kkc.CLASS (K1, kk._body_fn).
kk._constructor_exec() {   # INST CLASS ARGS...
    [[ $- == *a* ]] && set +a          # set -a: see THE CORE above kk._invoke
    local __kk_ax=$? __kk_inst="$1" __kk_cls="$2"
    shift 2
    local __kk_bv="${__kk_cls}_constructor_body"
    [[ -n "${!__kk_bv:-}" ]] || { (( __kk_ax )) || set -a; return 0; }
    kk._invoke "$__kk_inst" "$__kk_cls" "__kkc.$__kk_cls" "$@"
}

# Destroy an instance: destructor (if the class declares one), lazy globals,
# data + class vars, every per-instance wrapper. The wrapper list comes from
# the class tables (props + methods + the four fixed ones), so it also covers
# methods added later with defineMethod. No fork, no compgen (F1).
kk._delete() {   # INST
    local __kk_inst="$1"
    local __kk_cv="${__kk_inst}_class"
    local __kk_cls="${!__kk_cv:-}"
    local __kk_dv="${__kk_cls}_destructor_name"
    local __kk_dtor="${!__kk_dv:-}"
    [[ -n "$__kk_dtor" ]] && kk._call "$__kk_inst" "$__kk_dtor"

    local -n __kk_ms="${__kk_cls}_class_methods"
    local -n __kk_ps="${__kk_cls}_class_properties"
    local -n __kk_lz="${__kk_cls}_lazy_inits"
    local __kk_x
    for __kk_x in "${!__kk_lz[@]}"; do unset "${__kk_inst}_lazy_${__kk_x}"; done
    unset "${__kk_inst}_data" "${__kk_inst}_class"
    local -a __kk_fns=("${__kk_inst}.property" "${__kk_inst}.call" "${__kk_inst}.parent" "${__kk_inst}.delete")
    for __kk_x in "${__kk_ms[@]}" "${__kk_ps[@]}"; do
        __kk_fns+=("${__kk_inst}.${__kk_x}")
    done
    unset -f "${__kk_fns[@]}"
}

# kk._class_static_api CLASS — (re)generate CLASS's class-level functions from
# its stored tables (${CLASS}_class_static_properties, _static_property_owner,
# _class_static_methods): the static property accessors CLASS.PROP and the
# static method dispatchers CLASS.METHOD. The bodies (CLASS.__static_METHOD) and
# the static values are not touched. Called by kk._build_class_runtime, and by
# the swallowed Pascal `build` of a unit sourced again (uses U20, C6): the
# re-run redefined CLASS.METHOD as a plain body function, which would otherwise
# replace the dispatcher (`TU20.GetCount` printed `count=` instead of `count=2`).
kk._class_static_api() {
    local class_name="$1" sp sm static_owner static_namerefs=""
    local -n __kk_sa_props="${class_name}_class_static_properties"
    local -n __kk_sa_owner="${class_name}_class_static_property_owner"
    local -n __kk_sa_meths="${class_name}_class_static_methods"

    # Static property accessors: Class.property = value / Class.property
    # (`${1-}` / `${..-}`: set -u safe, round 6 / P16 review F3; dumped into
    # .ckk caches, format 3)
    for sp in "${__kk_sa_props[@]}"; do
        static_owner="${__kk_sa_owner[$sp]:-$class_name}"
        eval "${class_name}.${sp}() {
                if [[ \"\${1-}\" == \"=\" ]]; then
                    ${static_owner}_static_${sp}=\"\${2-}\"
                else
                    echo \"\${${static_owner}_static_${sp}-}\"
                fi
            }"
        # +x: export-safe, as the body functions' binds (round 6 / P16, E1);
        # dumped into .ckk caches (format 3)
        static_namerefs+="local -n +x $sp=${static_owner}_static_${sp}; "
    done

    # Static methods: Class.method args
    #
    # The body ALWAYS lives in its own function Class.__static_NAME (F5): a
    # `return N` inside it then comes back to the wrapper, which finishes
    # its bookkeeping and returns N. Before, the body was inlined into the
    # wrapper, so `return` aborted the wrapper mid-way: the 5.2 path leaked
    # its scratch file and lost stdout, the 5.3 funsub path swallowed the
    # status, and a failing last command reported printf's 0 on both.
    # Static-property namerefs are declared in the wrapper and reach the
    # body through bash's dynamic scoping.
    #
    # Two dispatcher shapes (pinned by test 114):
    #   * no static properties -> THIN: stdout flows straight through, no
    #     capture, no fork on any bash version (the string.* utility path).
    #   * static properties    -> CAPTURING: stdout is captured into REPLY
    #     and re-printed. REPLY is the return channel for a STATEFUL static
    #     method (a singleton's getInstance, test 026): `$(Class.m)` would
    #     run it in a subshell and lose the state mutation, so callers do
    #     `Class.m >/dev/null; use "$REPLY"`. bash 5.3+ captures with a
    #     funsub (no fork); 5.2 uses a scratch file (as before).
    #
    # Scope isolation (round 5 / P15, K2, DR16a): a static method binds no
    # instance, so called from a member body it would see — and write — the
    # caller's properties, static properties and this / __inst__ / __class__ /
    # state through bash's dynamic scope. Every dispatcher therefore starts by
    # shadowing them with plain unset locals (only under a frame: at the top
    # level `[[ -R __kk_props ]]` is the whole cost); the dummy `__kk_shd` keeps
    # the list from ever being a bare `local`. The shadow comes BEFORE the
    # static-property namerefs, which then convert a same-named shadow into the
    # static's own nameref. A capturing dispatcher then names ITS statics as
    # the caller table (`__kk_k2_none` = no instance properties), so its own
    # callees shadow them in turn. Dumped into .ckk caches: a change here bumps
    # __KK_CKK_FORMAT.
    local __kk_k2sh='[[ -R __kk_props ]] && local __kk_shd "${__kk_props[@]}" "${__kk_sprops[@]}" this __inst__ __class__ state __kk_self'
    local __kk_k2fat="local -n __kk_props=__kk_k2_none __kk_sprops=${class_name}_class_static_properties"
    # set -a (round 6 / P16, review F1): allexport would export the static-
    # property namerefs with their TARGET NAMES (and the dispatcher's locals);
    # it is off from here to the body call, which runs with the caller's
    # allexport (__kk_sa = 0: it was on). Dumped into .ckk caches (format 3).
    local __kk_k2a='[[ $- == *a* ]] && set +a; local __kk_sa=$?'
    local __kk_has_funsub=0
    if (( BASH_VERSINFO[0] > 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] >= 3) )); then
        __kk_has_funsub=1
    fi

    # A `static func` (round 7, fv ledger K-2, owner Q4): its stored text ends
    # with the func marker (__KK_FUNC_MARK; kk._build_class_runtime defines its
    # body CLASS.__static_M without that line), so its dispatcher also saves
    # the caller's RESULT (__kk_sfl) and its tail (__kk_sft / __kk_sfr) answers
    # by the instance rule: an explicit kk._return -> its value (as before);
    # else rc 0 -> RESULT as the body left it, rc != 0 -> the caller's RESULT
    # and no answer. A static func prints its answer on every call (also a
    # direct one, as before); a capturing dispatcher appends it to REPLY. A
    # `static proc` dispatcher is unchanged. Dumped into .ckk caches (format 7).
    # The status is returned quoted: an IFS with a digit in it would split it
    # (FM-N37; format 8).
    local __kk_sb __kk_sfl __kk_sft __kk_sfr
    for sm in "${__kk_sa_meths[@]}"; do
        __kk_sb="${class_name}_static_method_body_${sm}"
        __kk_sb=${!__kk_sb-}
        __kk_sft="" __kk_sfr=""
        # (the marker compared by its last characters: see kk._body_fn)
        if ! [ "${__kk_sb: -${#__KK_FUNC_MARK}}" = "$__KK_FUNC_MARK" ]; then
            __kk_sfl=""
        else
            __kk_sfl='local __kk_caller_result=${RESULT-}'
            __kk_sft='elif (( __kk_status )); then RESULT=$__kk_caller_result
                    else printf "%s" "${RESULT-}"'
            __kk_sfr='elif (( __kk_status )); then RESULT=$__kk_caller_result
                    else REPLY+=${RESULT-}'
        fi
        if (( ${#__kk_sa_props[@]} == 0 )); then
            eval "${class_name}.${sm}() {
                    ${__kk_k2sh}
                    local __kk_return_set=0
                    local __kk_return_value=\"\"
                    local __kk_return_silent=1
                    ${__kk_sfl}
                    ${class_name}.__static_${sm} \"\$@\"
                    local __kk_status=\$?
                    if (( __kk_return_set )); then
                        printf \"%s\" \"\$__kk_return_value\"
                    ${__kk_sft}
                    fi
                    return \"\$__kk_status\"
                }"
        elif (( __kk_has_funsub )); then
            # The assignment's status is the funsub's status = the body's.
            eval "${class_name}.${sm}() {
                    ${__kk_k2sh}
                    ${__kk_k2a}
                    ${static_namerefs}
                    ${__kk_k2fat}
                    local __kk_return_set=0
                    local __kk_return_value=\"\"
                    local __kk_return_silent=1
                    ${__kk_sfl}
                    (( __kk_sa )) || set -a
                    REPLY=\${ ${class_name}.__static_${sm} \"\$@\"; }
                    local __kk_status=\$?
                    if (( __kk_return_set )); then
                        REPLY+=\"\$__kk_return_value\"
                    ${__kk_sfr}
                    fi
                    printf \"%s\" \"\$REPLY\"
                    return \"\$__kk_status\"
                }"
        else
            eval "${class_name}.${sm}() {
                    ${__kk_k2sh}
                    ${__kk_k2a}
                    ${static_namerefs}
                    ${__kk_k2fat}
                    local __kk_return_set=0
                    local __kk_return_value=\"\"
                    local __kk_return_silent=1
                    local __kk_static_out=\"\${TMPDIR:-/tmp}/.kk_static_\${BASHPID}_\${RANDOM}\${RANDOM}\"
                    ${__kk_sfl}
                    (( __kk_sa )) || set -a
                    ${class_name}.__static_${sm} \"\$@\" >\"\$__kk_static_out\"
                    local __kk_status=\$?
                    REPLY=\"\$(<\"\$__kk_static_out\")\"
                    rm -f \"\$__kk_static_out\"
                    if (( __kk_return_set )); then
                        REPLY+=\"\$__kk_return_value\"
                    ${__kk_sfr}
                    fi
                    printf \"%s\" \"\$REPLY\"
                    return \"\$__kk_status\"
                }"
        fi
    done
}

# kk._decl_token WHO CLASS NARGS TOKEN — round 5 / P13 (finding K3b, DR17): may
# the definition-token loop of defineClass / kk._build_class_runtime take TOKEN
# with NARGS words left (TOKEN included)? rc 0 yes; rc 2 printed: an UNKNOWN
# token — names are exact (under nocasematch PROPERTY used to be taken; with it
# off it was dropped silently by `*) shift`) — or a token MISSING its
# arguments (`method m` without a body looped forever: `shift 3` fails with two
# words left and shifts nothing).
kk._decl_token() {
    local __kk_n
    case $4 in
        static_property|property|constructor) __kk_n=2 ;;
        static_method|lazy_property|method|procedure|function) __kk_n=3 ;;
        nofields) __kk_n=4 ;;   # nofields method|procedure|function NAME BODY (K-8)
        *)
            echo "$1: unknown token '$4' in the declaration of class '$2' (tokens: property static_property static_method method procedure function lazy_property constructor nofields)" >&2
            return 2
            ;;
    esac
    (( $3 >= __kk_n )) && return 0
    echo "$1: token '$4' in the declaration of class '$2' is missing its arguments ($(( __kk_n - 1 )) expected after it)" >&2
    return 2
}

# kk._new_define FN CLASS — define the function FN as CLASS's constructor
# (`CLASS.new INSTNAME ARGS...`). ONE template (round 5 / P14, DR18 (3)):
# kk._build_class_runtime defines CLASS.new with it, and the declarative
# kk.decl._install_new_wrapper defines CLASS.__decl_new_impl with it — before
# P14 that one re-read CLASS.new back through `$(declare -f)` (a fork per
# class) and renamed it; the text is the same, so it is generated again.
# CLASS is a validated identifier (both callers check it first).
#
# Constructor function: materialize the instance by substituting the
# (validated) instance name into the class template with a pure-bash
# replacement and eval'ing it (no fork). Methods added later with
# defineMethod are already in the template (F3), so nothing else to do.
#
# Instance-name check (round 3 / P11, M3 + review remark R1): .new is the
# hottest builder path, and on bash 5.2 a call of kk._is_ident (function
# call + two locale switches, as it was then) cost +17.6 us per .new. So
# the check is INLINED here as an explicit-letter glob (round 4 / P12 kept
# it: the helper no longer switches the locale, but the call itself is
# still the cost on this path) — every allowed character
# listed, NO ranges: a bracket of explicit characters is matched by
# character equality, never by collation, so it is exact in every locale
# and with globasciiranges on or off (critic probe m3d, list_g). Its one
# weakness is `shopt -s nocasematch`, whose case folding lets the dotted
# İ / dotless ı match i/I — so under nocasematch it falls back to
# kk._is_ident. No =~, so BASH_REMATCH is untouched.
# THIS INLINE COPY MUST STAY EQUIVALENT TO kk._is_ident (the single
# definition of the rule); test 135 C5 runs one name table through both
# in every locale × globasciiranges × nocasematch combination.
# Then the taken names (uses U2b, "Taken names" at the top): a verb, a
# class or a declared namespace is refused — one ownership test (R14) and
# one assoc lookup; nothing lists the function table.
kk._new_define() {   # FN CLASS
    local class_name="$2"
    local __kk_new_guard='if [[ ":$BASHOPTS:" != *:nocasematch:* ]]; then
            [[ -n "$instname" && "$instname" != [!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_]* && "$instname" != *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_]* ]]
        else
            kk._is_ident "$instname"
        fi || { echo "Invalid instance name: $instname" >&2; return 1; }
        [[ ${__KKLASS_TABLES[@]@a} == A ]] || kk._class_tables
        [[ -z ${_KKLASS_TAKEN[$instname]+x} ]] || { kk._new_refused "$instname"; return 1; }'
    eval "${1}() {
        local instname=\"\$1\"
        shift
        ${__kk_new_guard}
        eval \"\${${class_name}_instance_template//__INST__/\$instname}\"

        if [[ -n \"\$${class_name}_constructor_body\" ]]; then
            local __inst__=\"\$instname\"
            kk._constructor_exec \"\$instname\" \"${class_name}\" \"\$@\"
        fi
    }"
}

kk._build_class_runtime() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk._build_class_runtime "$@"; return; }   # exact names (K3)
    local class_name="$1"
    local parent_class="$2"
    shift 2
    # (the producers' channels, kk._processMethodBody / kk._method_wrapper_text:
    # locals of the build, never globals — a leak was a base slot of every
    # chained load image, kklass/docs/dev/archive/IMAGE_PLAN.md F3)
    local METHOD_BODY="" METHOD_WRAPPER=""

    # SECURITY: class_name, parent_class and every member name below are
    # interpolated into eval'd metadata assignments and generated function
    # names. The declarative defineClass path validates these before calling
    # us, but this function is also reachable directly and via other builders,
    # so validate here too (defense in depth). Reject anything that is not a
    # plain bash identifier.
    if [[ -z "$class_name" ]]; then
        echo "kk._build_class_runtime: class name is required" >&2
        return 1
    fi
    kk.decl._validate_ident "$class_name" "class name" || return 1
    kk.decl._validate_ident "$parent_class" "parent class name" || return 1

    # Lazy classes (LAZY_PLAN H4): a lazy class of this name is loaded before
    # anything below judges or replaces it, and so is the parent chain the
    # build copies from (declareClass did both for endImplementation's call)
    if [[ -n ${_KKLASS_LAZY[*]+x} ]]; then
        kk._lazy_pre "$class_name" || :
        if ! kk._lazy_pre "$parent_class"; then
            echo "kk._build_class_runtime: class '$class_name' not built: its parent class '$parent_class' cannot be loaded" >&2
            return 1
        fi
    fi

    # Declaration sites ("Duplicate identifier", uses U2a — see the top of this
    # file), checked BEFORE any runtime state is created/replaced below, so an
    # already-built original is left fully intact. endImplementation builds a
    # class declareClass already judged: its site is the declaration's. A raw
    # call is judged here: another site -> rc 1, the same site again -> one
    # WARNING and rc 0 without rebuilding. The site is registered at the end,
    # once the class is built.
    local __kk_site __kk_site_tty __kk_site_open __kk_taken_kind
    if [[ ${FUNCNAME[1]-} == endImplementation && ${__KKLASS_TABLES[@]@a} == A \
          && -n ${_KKLASS_DECL_SITE[$class_name]+x} ]]; then
        __kk_site=${_KKLASS_DECL_SITE[$class_name]}
    else
        kk._class_verdict "$class_name"
        case $? in
            1) return 1 ;;
            2) return 0 ;;
            3) return 1 ;;     # a DSL verb or a function namespace (printed)
        esac
    fi

    # Collect properties and methods (including inherited)
    local -a props_arr=()
    local -a meths_arr=()
    local -A meth_bodies
    local -A meth_index  # For fast lookup
    local -A meth_owner=()  # method -> DEFINING class (Pascal 'inherited' semantics)
    local -A own_raw_bodies=()  # methods declared HERE: raw body, processed after the parse (F11)
    local -A own_meth_type=()
    local -A own_nofields=()    # methods declared here with the token nofields (K-8)
    local __kk_nf=0
    local constructor_body=""
    # Loop variables of the member walks below. Without `local` every class
    # definition clobbered the caller's p/m/sm/sp/wm — and kcl units define
    # their classes at source time, so `source tlist.sh` silently overwrote a
    # script's own $p and $m (G8-04).
    local m p sm sp wm

    # Static members support (lazy initialization)
    local has_static_members=false
    local -a static_props_arr=()
    local -a static_meths_arr=()
    local -A static_meth_bodies
    local -A static_prop_owner=()
    local -A static_prop_index=()
    local -A static_meth_owner=()
    local -A static_meth_index=()
    
    # Computed and lazy properties support
    local -A computed_getters=()
    local -A computed_setters=()
    local -A lazy_inits=()

    # Inherit from parent class if specified
    if [[ -n "$parent_class" ]]; then
        # an ancestor from a pre-U2b cache: its template + body functions (K1)
        kk._body_fns_old "$parent_class"
        # Copy parent properties using name reference (bash 4.3+)
        local parent_props_var="${parent_class}_class_properties"
        if declare -p "$parent_props_var" &>/dev/null; then
            local -n parent_props_ref="$parent_props_var"
            props_arr+=("${parent_props_ref[@]}")
        fi

        # Copy parent methods using name reference
        local parent_meths_var="${parent_class}_class_methods"
        if declare -p "$parent_meths_var" &>/dev/null; then
            local -n parent_meths_ref="$parent_meths_var"
            meths_arr+=("${parent_meths_ref[@]}")

            # Copy parent method bodies and index. The OWNER (defining class)
            # travels along: for a method the parent itself inherited, keep the
            # original defining class, not the parent.
            for m in "${parent_meths_ref[@]}"; do
                local parent_body_var="${parent_class}_method_body_${m}"
                meth_bodies["$m"]="${!parent_body_var:-}"
                meth_index["$m"]=1
                local parent_owner_var="${parent_class}_class_method_owner[$m]"
                meth_owner["$m"]="${!parent_owner_var:-$parent_class}"
            done
        fi

        local parent_getters_var="${parent_class}_computed_getters"
        if declare -p "$parent_getters_var" &>/dev/null; then
            local -n parent_getters_ref="$parent_getters_var"
            for p in "${!parent_getters_ref[@]}"; do
                computed_getters["$p"]="${parent_getters_ref[$p]}"
            done
        fi

        local parent_setters_var="${parent_class}_computed_setters"
        if declare -p "$parent_setters_var" &>/dev/null; then
            local -n parent_setters_ref="$parent_setters_var"
            for p in "${!parent_setters_ref[@]}"; do
                computed_setters["$p"]="${parent_setters_ref[$p]}"
            done
        fi

        local parent_lazy_var="${parent_class}_lazy_inits"
        if declare -p "$parent_lazy_var" &>/dev/null; then
            local -n parent_lazy_ref="$parent_lazy_var"
            for p in "${!parent_lazy_ref[@]}"; do
                lazy_inits["$p"]="${parent_lazy_ref[$p]}"
            done
        fi

        local parent_static_props_var="${parent_class}_class_static_properties"
        local parent_static_prop_owner_var="${parent_class}_class_static_property_owner"
        if declare -p "$parent_static_props_var" &>/dev/null; then
            local -n parent_static_props_ref="$parent_static_props_var"
            local -n parent_static_prop_owner_ref="$parent_static_prop_owner_var"
            local inherited_static_prop
            for inherited_static_prop in "${parent_static_props_ref[@]}"; do
                if [[ -z "${static_prop_index[$inherited_static_prop]+x}" ]]; then
                    static_props_arr+=("$inherited_static_prop")
                    static_prop_index["$inherited_static_prop"]=1
                fi
                static_prop_owner["$inherited_static_prop"]="${parent_static_prop_owner_ref[$inherited_static_prop]:-$parent_class}"
            done
            if (( ${#parent_static_props_ref[@]} > 0 )); then
                has_static_members=true
            fi
        fi

        local parent_static_meths_var="${parent_class}_class_static_methods"
        local parent_static_meth_owner_var="${parent_class}_class_static_method_owner"
        if declare -p "$parent_static_meths_var" &>/dev/null; then
            local -n parent_static_meths_ref="$parent_static_meths_var"
            local -n parent_static_meth_owner_ref="$parent_static_meth_owner_var"
            local inherited_static_method
            for inherited_static_method in "${parent_static_meths_ref[@]}"; do
                if [[ -z "${static_meth_index[$inherited_static_method]+x}" ]]; then
                    static_meths_arr+=("$inherited_static_method")
                    static_meth_index["$inherited_static_method"]=1
                fi
                static_meth_owner["$inherited_static_method"]="${parent_static_meth_owner_ref[$inherited_static_method]:-$parent_class}"
                local static_body_owner="${static_meth_owner[$inherited_static_method]}"
                local parent_static_body_var="${static_body_owner}_static_method_body_${inherited_static_method}"
                static_meth_bodies["$inherited_static_method"]="${!parent_static_body_var:-}"
            done
            if (( ${#parent_static_meths_ref[@]} > 0 )); then
                has_static_members=true
            fi
        fi
    fi

    # Parse class definition (can override parent methods)
    while [[ $# -gt 0 ]]; do
        # an EMPTY word is skipped, as before round 5 (review F7: an optional
        # argument passed as "$x" when it is empty); only a word is refused
        [[ -n $1 ]] || { shift; continue; }
        kk._decl_token kk._build_class_runtime "$class_name" $# "$1" || return 2
        case "$1" in
            static_property)
                kk.decl._validate_static "$2" "static property name" || return 1
                has_static_members=true
                if [[ -z "${static_prop_index[$2]+x}" ]]; then
                    static_props_arr+=("$2")
                    static_prop_index["$2"]=1
                fi
                static_prop_owner["$2"]="$class_name"
                shift 2
                ;;
            static_method)
                kk.decl._validate_static "$2" "static method name" || return 1
                has_static_members=true
                if [[ -z "${static_meth_index[$2]+x}" ]]; then
                    static_meths_arr+=("$2")
                    static_meth_index["$2"]=1
                fi
                static_meth_owner["$2"]="$class_name"
                static_meth_bodies["$2"]="$3"
                shift 3
                ;;
            property)
                kk.decl._validate_member "$2" "property name" || return 1
                local prop_name="$2"
                props_arr+=("$prop_name")
                shift 2
                
                # Check if next arguments are getter/setter methods
                # Method names starting with "get" or "set" are treated as computed accessors
                # Consume following getter/setter methods until we hit a keyword or non-accessor
                local keyword_str=" property static_property static_method method procedure function lazy_property constructor nofields "
                while [[ $# -gt 0 ]]; do
                    # Peek at next argument
                    local peek_arg="$1"
                    
                    # Check if it's a keyword
                    if [[ "$keyword_str" == *" $peek_arg "* ]]; then
                        break
                    fi
                    
                    # Check if it's a getter/setter by prefix
                    # Allows both "get"/"set" and "_get"/"_set"
                    case "$peek_arg" in
                        get* | _get*)
                            kk.decl._validate_member "$peek_arg" "getter name" || return 1
                            computed_getters["$prop_name"]="$peek_arg"
                            shift
                            ;;
                        set* | _set*)
                            kk.decl._validate_member "$peek_arg" "setter name" || return 1
                            computed_setters["$prop_name"]="$peek_arg"
                            shift
                            ;;
                        *)
                            # Not a getter/setter, stop processing
                            break
                            ;;
                    esac
                done
                ;;
            lazy_property)
                # usage: lazy_property PROP INIT_METHOD
                kk.decl._validate_member "$2" "lazy property name" || return 1
                kk.decl._validate_member "$3" "lazy init method name" || return 1
                props_arr+=("$2")
                lazy_inits["$2"]="$3"
                shift 3
                ;;
            method|procedure|function)
                kk.decl._validate_member "$2" "method name" || return 1
                local meth_type="$1"
                # Check if method already exists (override) using fast lookup
                if [[ -z "${meth_index[$2]:-}" ]]; then
                    meths_arr+=("$2")
                    meth_index["$2"]=1
                fi
                # Declared (or overridden) here: this class is the defining one.
                meth_owner["$2"]="$class_name"

                # Keep the raw body; it is finalized (kk._processMethodBody)
                # after the whole definition is parsed (F11).
                own_raw_bodies["$2"]="$3"
                own_meth_type["$2"]="$meth_type"
                own_nofields["$2"]=$__kk_nf
                __kk_nf=0
                shift 3
                ;;
            nofields)
                # K-8: `nofields method|procedure|function NAME BODY`
                case $2 in
                    method|procedure|function) ;;
                    *) echo "kk._build_class_runtime: token 'nofields' in the declaration of class '$class_name' must be followed by method, procedure or function (got '$2')" >&2
                       return 2 ;;
                esac
                __kk_nf=1
                shift
                ;;
            constructor)
                # Store constructor body for processing later (after all methods are collected)
                constructor_body="$2"
                shift 2
                ;;
            *)      # refused above (kk._decl_token, K3b)
                return 2
                ;;
        esac
    done

    # A static property and a static method of the same name would both be
    # CLASS.NAME — the method dispatcher silently replaced the property
    # accessor (P11/M1, DR9). Checked over the MERGED lists, so an inherited
    # static of the other kind is caught too; nothing is stored yet.
    for sp in "${static_props_arr[@]}"; do
        if [[ -n "${static_meth_index[$sp]+x}" ]]; then
            kk.decl._error "Static member clash in class '${class_name}': '${sp}' is both a static property and a static method (both would be the function ${class_name}.${sp})"
            return 1
        fi
    done

    # An instance property (plain, lazy, computed — inherited or own) and a
    # static property of the same name are both the variable NAME inside a
    # member body, and the static one hid the instance property (round 4 /
    # P12, V1, DR10). Merged lists again: every build path ends here (the
    # declarative verbs checked their own tables + the built parent already).
    if (( ${#static_props_arr[@]} > 0 && ${#props_arr[@]} > 0 )); then
        local -A __kk_prop_index=()
        for p in "${props_arr[@]}"; do __kk_prop_index["$p"]=1; done
        for sp in "${static_props_arr[@]}"; do
            if [[ -n "${__kk_prop_index[$sp]+x}" ]]; then
                kk.decl._prop_clash_error "$class_name" "$sp"
                return 1
            fi
        done
    fi

    # Finalize the bodies declared here (the func marker; no text rewrite
    # since R2_P8). A nofields body (the token, or a text that starts with the
    # marker) gets the marker in front and is checked against every name the
    # class binds (K-8, kk._nofields_check) — before anything is stored, so a
    # refused rebuild leaves the class as it was.
    local __kk_om
    for __kk_om in "${!own_raw_bodies[@]}"; do
        kk._processMethodBody "$class_name" "$__kk_om" "${own_raw_bodies[$__kk_om]}" "${own_meth_type[$__kk_om]}"
        if [ "${METHOD_BODY:0:${#__KK_NOFIELDS_MARK}}" = "$__KK_NOFIELDS_MARK" ]; then
            own_nofields["$__kk_om"]=1
        elif (( ${own_nofields[$__kk_om]:-0} )); then
            METHOD_BODY=$__KK_NOFIELDS_MARK$METHOD_BODY
        fi
        if (( ${own_nofields[$__kk_om]:-0} )); then
            kk._nofields_check "$class_name" "$__kk_om" "${METHOD_BODY:${#__KK_NOFIELDS_MARK}}" props_arr static_props_arr || return 1
        fi
        meth_bodies["$__kk_om"]="$METHOD_BODY"
    done

    # a class built before (a rebuild): see the body functions below (K1)
    local __kk_rebuild=0
    declare -p "${class_name}_class_methods" &>/dev/null && __kk_rebuild=1

    # Store class metadata for inheritance
    eval "${class_name}_class_properties=(\"\${props_arr[@]}\")"
    eval "${class_name}_class_methods=(\"\${meths_arr[@]}\")"
    eval "${class_name}_class_static_properties=(\"\${static_props_arr[@]}\")"
    eval "${class_name}_class_static_methods=(\"\${static_meths_arr[@]}\")"
    eval "declare -gA ${class_name}_class_static_property_owner=()"
    eval "declare -gA ${class_name}_class_static_method_owner=()"
    eval "${class_name}_parent_class=\"$parent_class\""
    for p in "${!static_prop_owner[@]}"; do
        eval "${class_name}_class_static_property_owner[\"$p\"]=\"${static_prop_owner[$p]}\""
    done
    for m in "${!static_meth_owner[@]}"; do
        eval "${class_name}_class_static_method_owner[\"$m\"]=\"${static_meth_owner[$m]}\""
    done
    # The bind template the body functions expand with one `local -n +x`
    # (perf round K2, see there): written here, with the property tables it
    # mirrors — this is the only writer of those tables (a rebuild after
    # kk.class --forget rewrites both); dumped into .ckk caches (format 5).
    kk._class_binds_build "$class_name"
    # Instance-method owners (defining class of each body) — the anchor for
    # Pascal-correct `inherited`/.parent resolution.
    eval "declare -gA ${class_name}_class_method_owner=()"
    for m in "${!meth_owner[@]}"; do
        eval "${class_name}_class_method_owner[\"$m\"]=\"${meth_owner[$m]}\""
    done
    
    # Store computed property getters/setters
    eval "declare -gA ${class_name}_computed_getters"
    eval "declare -gA ${class_name}_computed_setters"
    for p in "${!computed_getters[@]}"; do
        eval "${class_name}_computed_getters[\"$p\"]=\"${computed_getters[$p]}\""
    done
    for p in "${!computed_setters[@]}"; do
        eval "${class_name}_computed_setters[\"$p\"]=\"${computed_setters[$p]}\""
    done
    eval "declare -gA ${class_name}_lazy_inits"
    for p in "${!lazy_inits[@]}"; do
        eval "${class_name}_lazy_inits[\"$p\"]=\"${lazy_inits[$p]}\""
    done
    
    # Create method resolution cache for performance
    eval "declare -gA ${class_name}_method_cache"
    
    for m in "${meths_arr[@]}"; do
        eval "${class_name}_method_body_${m}=\${meth_bodies[\$m]}"
        # The body function (K1, kk._body_fn): for the methods this class
        # DEFINES — dispatch names the owner. A rebuild (same file after
        # kk.class --forget, U20) of a class whose method is now inherited
        # redefines the function it had with the inherited text, as the
        # variable above: an instance made before still runs THAT (its
        # wrapper names this class), exactly as the variable did before K1.
        if [[ ${meth_owner[$m]:-$class_name} == "$class_name" ]] \
           || { (( __kk_rebuild )) && declare -F "__kkm.${class_name}.${m}" >/dev/null; }; then
            kk._body_fn "__kkm.${class_name}.${m}" "${meth_bodies[$m]}"
        fi

        # Pre-populate cache: method resolves to its DEFINING class (owner), so
        # dispatch pushes the owner as the frame class and `inherited`/.parent
        # inside the body walks up from where the body was defined (Pascal
        # semantics), not from the instance's class.
        eval "${class_name}_method_cache[\"${m}\"]=\"${meth_owner[$m]:-$class_name}\""
    done

    for m in "${static_meths_arr[@]}"; do
        eval "${class_name}_static_method_body_${m}=\${static_meth_bodies[\$m]}"
    done
    
    # The constructor body is stored as written: `$this.NAME` in it is a plain
    # call of the instance wrapper (no text rewrite since R2_P8).

    # ---- instance template (P4a) -------------------------------------------
    # An instance is: its data array, its class variable and ONE-LINE wrappers
    # that forward to the shared kk._* runtime with the instance name as the
    # first argument. `__INST__` is replaced by the (validated) instance name at
    # .new time. Nothing else is generated per instance any more.
    local prop_funcs=""
    for p in "${props_arr[@]}"; do
        if [[ -n "${computed_getters[$p]:-}${computed_setters[$p]:-}" ]]; then
            prop_funcs+=$'\n'"__INST__.$p() { kk._prop_computed __INST__ $class_name $p '${computed_getters[$p]:-}' '${computed_setters[$p]:-}' \"\$@\"; }"
        elif [[ -n "${lazy_inits[$p]:-}" ]]; then
            prop_funcs+=$'\n'"__INST__.$p() { kk._prop_lazy __INST__ $class_name $p ${lazy_inits[$p]} '' \"\$@\"; }"
        else
            prop_funcs+=$'\n'"__INST__.$p() { kk._prop_plain __INST__ $class_name $p \"\$@\"; }"
        fi
    done

    local meth_funcs=""
    for m in "${meths_arr[@]}"; do
        # The wrapper names the DEFINING class (owner) of the method, see kk._exec.
        kk._method_wrapper_text "$m" "${meth_owner[$m]:-$class_name}"
        meth_funcs+="$METHOD_WRAPPER"
    done

    local parent_func=""
    if [[ -n "$parent_class" ]]; then
        parent_func=$'\n'"__INST__.parent() { kk._parent __INST__ \"\$@\"; }"
    fi

    local instance_template
    instance_template="declare -gA __INST___data
__INST___class=\"${class_name}\"
__INST__.property() { kk._property __INST__ \"\$@\"; }${prop_funcs}${meth_funcs}
__INST__.call() { kk._call __INST__ \"\$@\"; }${parent_func}
__INST__.delete() { kk._delete __INST__ \"\$@\"; }"

    # Store template for this class (.new evals it; the compiler dumps it)
    eval "${class_name}_instance_template=\$instance_template"

    # Process constructor body to support parent.constructor syntax
    if [[ -n "$parent_class" && "$constructor_body" == *"parent.constructor"* ]]; then
        # Replace parent.constructor with actual parent class constructor call
        constructor_body="${constructor_body//parent.constructor/${parent_class}.constructor}"
    fi
    
    # Store constructor body, and its function (K1); none for an empty one
    # (.new and kk._constructor_exec skip it), a rebuild drops a stale one
    eval "${class_name}_constructor_body=\$constructor_body"
    if [[ -n $constructor_body ]]; then
        kk._body_fn "__kkc.${class_name}" "$constructor_body"
    else
        unset -f "__kkc.${class_name}"
    fi

    # Create static members if needed (lazy approach)
    if [[ "$has_static_members" == "true" ]]; then
        # Initialize static properties as global variables
        for sp in "${static_props_arr[@]}"; do
            local static_owner="${static_prop_owner[$sp]:-$class_name}"
            if [[ "$static_owner" == "$class_name" ]]; then
                eval "${class_name}_static_${sp}=\"\""
            fi
        done
        
        # The static method bodies, each in its own function
        # Class.__static_NAME (see kk._class_static_api for why). A static
        # func's text ends with the func marker: the function is defined
        # without it, its dispatcher answers (round 7, K-2; .ckk format 7).
        for sm in "${static_meths_arr[@]}"; do
            local sm_body="${static_meth_bodies[$sm]}"
            if [ "${sm_body: -${#__KK_FUNC_MARK}}" = "$__KK_FUNC_MARK" ]; then sm_body=${sm_body:0:${#sm_body}-${#__KK_FUNC_MARK}}; fi
            eval "${class_name}.__static_${sm}() {
                ${sm_body}
            }"
        done

        # The class-level API — static property accessors and static method
        # dispatchers — generated from the tables stored above (the same
        # helper restores it when a Pascal unit is sourced again, uses U20).
        kk._class_static_api "$class_name"
    fi

    # Constructor function CLASS.new: the one template, kk._new_define (P14).
    kk._new_define "${class_name}.new" "$class_name"

    # Constructor caller for explicit parent-constructor chaining. A thin wrapper
    # to the generic helper — the body is never embedded here (a body with quotes
    # or semicolons would otherwise corrupt this generated function).
    eval "${class_name}.constructor() { kk._invoke_constructor ${class_name} \"\$@\"; }"

    # Built: register the declaration site (and the unit, P4).
    kk._class_register "$class_name" "$__kk_site"

    # Debug note on the debug channel (stderr), never on stdout (P11).
    kk.debug "$class_name class created"
}

defineClass() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off defineClass "$@"; return; }   # exact names (K3)
    local class_name="$1"
    local parent_class="$2"
    local -a declared_methods=()
    local -A declared_method_seen=()
    local -A declared_method_body=()
    local constructor_body=""
    local keyword_str=" property static_property static_method method procedure function lazy_property constructor nofields "

    [[ -n "$class_name" ]] || {
        echo "defineClass: Usage: defineClass CLASS_NAME PARENT_CLASS [definition tokens...]" >&2
        return 1
    }

    shift 2

    # defineClass is ONE call: a refused declaration (Duplicate identifier) or
    # the same site again (WARNING, uses U20) ends the sink declareClass opened
    # and ignores the call as a whole.
    declareClass "$class_name" "$parent_class" || { kk.decl._sink_end "$class_name"; return 1; }
    if [[ ${__KK_SINK_OPEN-} == "$class_name" ]]; then
        kk.decl._sink_end "$class_name"
        return 0
    fi

    while [[ $# -gt 0 ]]; do
        # an EMPTY word is skipped, as before round 5 (review F7: an optional
        # argument passed as "$x" when it is empty); only a word is refused
        [[ -n $1 ]] || { shift; continue; }
        kk._decl_token defineClass "$class_name" $# "$1" || { kk.decl._abandon_class "$class_name" "$1"; return 2; }
        case "$1" in
            static_property)
                kk.decl._remember_static_property "$class_name" "$2" || { kk.decl._abandon_class "$class_name" "$2"; return 1; }
                shift 2
                ;;
            static_method)
                kk.decl._remember_static_method "$class_name" "$2" "$3" || { kk.decl._abandon_class "$class_name" "$2"; return 1; }
                shift 3
                ;;
            property)
                local prop_name="$2"
                local -a prop_decl=("$prop_name")
                local has_read_accessor=0
                local has_write_accessor=0
                shift 2

                while [[ $# -gt 0 ]]; do
                    local peek_arg="$1"
                    if [[ "$keyword_str" == *" $peek_arg "* ]]; then
                        break
                    fi

                    case "$peek_arg" in
                        get*|_get*)
                            prop_decl+=("read" "$peek_arg")
                            has_read_accessor=1
                            shift
                            ;;
                        set*|_set*)
                            prop_decl+=("write" "$peek_arg")
                            has_write_accessor=1
                            shift
                            ;;
                        *)
                            break
                            ;;
                    esac
                done

                if (( has_read_accessor )) && (( ! has_write_accessor )); then
                    prop_decl+=("write" "$prop_name")
                elif (( has_write_accessor )) && (( ! has_read_accessor )); then
                    prop_decl+=("read" "$prop_name")
                fi

                property "${prop_decl[@]}" || { kk.decl._abandon_class "$class_name" "$prop_name"; return 1; }
                ;;
            lazy_property)
                kk.decl._remember_lazy_property "$class_name" "$2" "$3" || { kk.decl._abandon_class "$class_name" "$2"; return 1; }
                shift 3
                ;;
            method|procedure|function)
                local legacy_kind="$1"
                local method_name="$2"
                local method_body="$3"

                if [[ "$legacy_kind" == "function" ]]; then
                    func "$method_name" || { kk.decl._abandon_class "$class_name" "$method_name"; return 1; }
                else
                    procedure "$method_name" || { kk.decl._abandon_class "$class_name" "$method_name"; return 1; }
                fi

                if [[ -z "${declared_method_seen[$method_name]:-}" ]]; then
                    declared_methods+=("$method_name")
                    declared_method_seen["$method_name"]=1
                fi
                declared_method_body["$method_name"]="$method_body"
                shift 3
                ;;
            nofields)
                # K-8: `nofields method|procedure|function NAME BODY` — the
                # modifier of the declarative DSL, for the next method token
                case $2 in
                    method|procedure|function) ;;
                    *) echo "defineClass: token 'nofields' in the declaration of class '$class_name' must be followed by method, procedure or function (got '$2')" >&2
                       kk.decl._abandon_class "$class_name" nofields; return 2 ;;
                esac
                nofields || { kk.decl._abandon_class "$class_name" nofields; return 1; }
                shift
                ;;
            constructor)
                constructor || { kk.decl._abandon_class "$class_name" constructor; return 1; }
                constructor_body="$2"
                shift 2
                ;;
            *)      # refused above (kk._decl_token, K3b)
                return 2
                ;;
        esac
    done

    endClass || return 1

    local method_name
    for method_name in "${declared_methods[@]}"; do
        implement "$class_name.$method_name" "${declared_method_body[$method_name]}" || return 1
    done

    if [[ -n "$constructor_body" ]]; then
        implementConstructor "$class_name" "$constructor_body" || return 1
    fi

    endImplementation "$class_name"
}

_defineMethodType() {
    local class_name="$1"
    local method_name="$2"
    local method_body="$3"
    local meth_type="${4:-method}"
    local func_name="${5:-Method}"
    # (the producers' channels, kk._processMethodBody / kk._method_wrapper_text:
    # locals here, never globals — image F3)
    local METHOD_BODY="" METHOD_WRAPPER=""
    
    # Validate inputs (a 4th public argument: nofields, K-8)
    [[ -z "$class_name" || -z "$method_name" || -z "$method_body" || ( -n ${6-} && ${6-} != nofields ) ]] && {
        echo "define${func_name}: Usage: define${func_name} CLASS_NAME METHOD_NAME BODY [nofields]" >&2
        return 1
    }
    # Both names are interpolated into eval'd assignments below; the method
    # name is an instance member like any other (reserved built-in names
    # refused, R2_P8).
    kk.decl._validate_ident "$class_name" "class name" || return 1
    kk.decl._validate_member "$method_name" "method name" || return 1

    # Check if class exists (a lazy class is loaded first: LAZY_PLAN H6)
    local class_meths_var="${class_name}_class_methods"
    if ! declare -p "$class_meths_var" &>/dev/null; then
        [[ -z ${_KKLASS_LAZY[*]+x} ]] || kk._lazy_pre "$class_name" || :
        if ! declare -p "$class_meths_var" &>/dev/null; then
            echo "define${func_name}: Class '$class_name' does not exist" >&2
            return 1
        fi
    fi

    # The body text (shared with defineClass): the func marker; a nofields
    # body (the argument, or a text that starts with the marker) gets the
    # marker and is checked against the class's bound names (K-8) BEFORE
    # anything below changes the class.
    kk._processMethodBody "$class_name" "$method_name" "$method_body" "$meth_type"
    if [ "${METHOD_BODY:0:${#__KK_NOFIELDS_MARK}}" != "$__KK_NOFIELDS_MARK" ] && [[ ${6-} == nofields ]]; then
        METHOD_BODY=$__KK_NOFIELDS_MARK$METHOD_BODY
    fi
    if [ "${METHOD_BODY:0:${#__KK_NOFIELDS_MARK}}" = "$__KK_NOFIELDS_MARK" ]; then
        kk._nofields_check "$class_name" "$method_name" "${METHOD_BODY:${#__KK_NOFIELDS_MARK}}" \
            "${class_name}_class_properties" "${class_name}_class_static_properties" || return 1
    fi
    
    # Get existing methods array
    local -n meths_ref="${class_name}_class_methods"
    local -A meth_index
    local m                    # loop var — never leak it (G8-04)

    # Build index of existing methods
    for m in "${meths_ref[@]}"; do
        meth_index["$m"]=1
    done
    
    # Check if method already exists (will override it)
    if [[ -z "${meth_index[$method_name]-}" ]]; then   # set -u: a NEW name has no key (P13 F4)
        meths_ref+=("$method_name")
    fi
    
    eval "${class_name}_method_body_${method_name}=\$METHOD_BODY"
    kk._body_fn "__kkm.${class_name}.${method_name}" "$METHOD_BODY"   # K1: this class now defines it
    kk._class_gen                                                      # the class changed (image F3)

    # Update class methods array in global scope
    eval "${class_name}_class_methods=(\"\${meths_ref[@]}\")"

    # F3: this class now DEFINES the method. For an INHERITED method the
    # template wrapper and the .call cache still named the parent as owner, so
    # the new body was silently ignored. Re-point owner + cache, and rewrite
    # (or add) the wrapper in the instance template so new instances get it.
    declare -p "${class_name}_class_method_owner" &>/dev/null || eval "declare -gA ${class_name}_class_method_owner=()"
    declare -p "${class_name}_method_cache" &>/dev/null || eval "declare -gA ${class_name}_method_cache=()"
    local -n __kk_dm_owner_ref="${class_name}_class_method_owner"
    local -n __kk_dm_cache_ref="${class_name}_method_cache"
    local -n __kk_dm_tpl_ref="${class_name}_instance_template"
    local __kk_dm_old_owner="${__kk_dm_owner_ref[$method_name]:-$class_name}"
    __kk_dm_owner_ref["$method_name"]="$class_name"
    __kk_dm_cache_ref["$method_name"]="$class_name"
    kk._method_wrapper_text "$method_name" "$__kk_dm_old_owner"
    local __kk_dm_old_wrapper="$METHOD_WRAPPER"
    kk._method_wrapper_text "$method_name" "$class_name"
    local __kk_dm_new_wrapper="$METHOD_WRAPPER"
    if [[ "$__kk_dm_tpl_ref" == *"$__kk_dm_old_wrapper"* ]]; then
        __kk_dm_tpl_ref="${__kk_dm_tpl_ref/"$__kk_dm_old_wrapper"/$__kk_dm_new_wrapper}"
    else
        __kk_dm_tpl_ref="${__kk_dm_tpl_ref/__INST__.delete() \{/${__kk_dm_new_wrapper}
__INST__.delete() \{}"
    fi

    # Known limitation: subclasses built BEFORE this call carry their own copy
    # of the method table (bodies are copied down at build time) and keep
    # resolving to what they copied. Say so once per affected subclass.
    local __kk_dm_sub __kk_dm_pv
    for __kk_dm_sub in "${!_KKLASS_CLASS_SOURCE[@]}"; do
        __kk_dm_pv="${__kk_dm_sub}_parent_class"
        if [[ "${!__kk_dm_pv:-}" == "$class_name" ]]; then
            echo "[kk] warning: define${func_name} ${class_name}.${method_name}: subclass '${__kk_dm_sub}' was built earlier and does not pick up this change" >&2
        fi
    done
    
    # Debug note on the debug channel (stderr), never on stdout (P11; was an
    # echo to stdout that leaked into addSerializable's callers).
    kk.debug "${func_name} '$method_name' added to class '$class_name'"
}

defineMethod() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off defineMethod "$@"; return; }   # exact names (K3)
    _defineMethodType "$1" "$2" "$3" "method" "Method" "${4-}"
}

defineProcedure() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off defineProcedure "$@"; return; }   # exact names (K3)
    _defineMethodType "$1" "$2" "$3" "procedure" "Procedure" "${4-}"
}

defineFunction() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off defineFunction "$@"; return; }   # exact names (K3)
    _defineMethodType "$1" "$2" "$3" "function" "Function" "${4-}"
}

kk.register_static_methods() {
    [[ a == A && $BASHOPTS == *nocasematch* ]] && { kk.decl._ncm_off kk.register_static_methods "$@"; return; }   # exact names (K3)
    local class_name="$1"
    local public_prefix="$2"
    local display_name="${3:-$1}"
    shift 3

    local -a method_names=("$@")
    local -a class_args=()
    local method_name public_name impl_name method_decl

    # Every name is checked BEFORE anything is generated (P11/M1, DR9): a
    # static named `new` used to REPLACE the class constructor, and the
    # PREFIX.__impl_NAME helper below was already eval'd by the time
    # defineClass refused a name. __impl_* is this helper's own namespace.
    for method_name in "${method_names[@]}"; do
        [[ -n "$method_name" ]] || {
            kk.decl._error "Error: ${display_name}: empty static method name"
            return 1
        }
        kk.decl._validate_static "$method_name" "static method name" || return 1
        case "$method_name" in
            __impl_*)
                kk.decl._error "Reserved static method name: '${method_name}' (kk.register_static_methods keeps each registered body in PREFIX.__impl_NAME)"
                return 1
                ;;
        esac
    done

    for method_name in "${method_names[@]}"; do
        public_name="${public_prefix}.${method_name}"
        impl_name="${public_prefix}.__impl_${method_name}"

        if ! declare -F "$public_name" >/dev/null; then
            echo "Error: ${display_name} method '$public_name' is not defined" >&2
            return 1
        fi

        kk._fn_text "$public_name" method_decl          # no fork (P14)
        kk._fn_text_cr method_decl || :                 # a $'\r' survives the eval (L7.2-K)
        method_decl="${method_decl#*$'\n'}"
        eval "${impl_name}() ${method_decl}"
        class_args+=("static_method" "$method_name" "${impl_name} \"\$@\"")
    done

    defineClass "$class_name" "" "${class_args[@]}" || return 1

    # The public PREFIX.NAME calls the registered body directly (no dispatcher),
    # so it carries the dispatchers' scope-isolation shadow itself (round 5 /
    # P15, DR16a: see kk._class_static_api).
    for method_name in "${method_names[@]}"; do
        public_name="${public_prefix}.${method_name}"
        impl_name="${public_prefix}.__impl_${method_name}"
        eval "${public_name}() {
            [[ -R __kk_props ]] && local __kk_shd \"\${__kk_props[@]}\" \"\${__kk_sprops[@]}\" this __inst__ __class__ state __kk_self
            ${impl_name} \"\$@\"
        }"
    done
}

# the declarative DSL (a unit of its own, found next to this file) — unless it is
# the unit that loaded kklass (U3 R5: kklass_decl loaded first loads kklass at its end)
[[ -n ${__KK_UNITS[kklass_decl]+x} ]] || kk.uses kklass_decl || return

# KKLASS_EXPORT_FUNCTIONS (round 5 / P13, finding K5, decision DR15) is gone:
# it exported the public verbs but not the internals, the class functions or
# the registries (assoc arrays cannot be exported), so a child could not even
# declareClass. A child shell bootstraps kbool itself: `source …/kbool.sh;
# kk.uses kklass` (or a unit header). One warning when it is still set: an
# environment read, so it is printed by kklass._settings (the settings hook,
# above), which an image start runs again.
