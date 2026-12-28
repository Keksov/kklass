#!/usr/bin/env bash
# StaticStatusIfs (FM-N37) - the status of a static method under an IFS that
# holds digits. The generated dispatchers of static methods ended with an
# unquoted `return $__kk_status`: word splitting cut the status to an empty
# word, bash said `return: : numeric argument required` and every status, 0
# too, came back as 2. All three shapes are called: the thin one (a
# class without static properties), the capturing one (with them: ${ } on bash
# 5.3+, a scratch file below) in the shape this bash builds; instance methods
# beside them (they were quoted). The statuses are compared with IFS already
# put back, by text.
#
# The same for the first use of a LAZY class (a load image's default): its stub
# loads the class (kk._lazy_load -> kk._lazy_need) and that returned unquoted
# too, so the first call of each class failed. And the cache format: the
# dispatchers are dumped into .ckk caches, so a format-7 one, with the unquoted
# `return`, is rebuilt or refused.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "StaticStatusIfs" "$(dirname "$0")" "$@"

KKLASS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$KKLASS_DIR/kklass.sh"
source "$KKLASS_DIR/kklass_pascal.sh"

TMPD="$(mktemp -d "${TMPDIR:-/tmp}/kk158.XXXXXX")" && TMPD="$(cd "$TMPD" && pwd)"
kk158_cleanup() { rm -rf "$TMPD"; }
kt_fixture_cleanup_register kk158_cleanup

class TIfsThin
    public
        static proc P
        static func F
        proc I
end
TIfsThin.P() { return "$1"; }
TIfsThin.F() { RESULT=v; return "$1"; }
TIfsThin.I() { return "$1"; }
build TIfsThin

class TIfsCap
    public
        static var n = 7
        static proc P
        static func F
        proc I
end
TIfsCap.P() { return "$1"; }
TIfsCap.F() { RESULT=v; return "$1"; }
TIfsCap.I() { return "$1"; }
build TIfsCap

TIfsThin.new kk158t
TIfsCap.new kk158c

# statuses CALL - GOT = the statuses of CALL 0, 1, 2, 3, 10, 123, each called
# with IFS = every digit; ERR = what the calls said on stderr
statuses() {
    local -a r=()
    local i s IFS
    : > "$TMPD/err"
    for i in 0 1 2 3 10 123; do
        IFS=0123456789
        "$1" "$i" >/dev/null 2>>"$TMPD/err"
        s="$?"
        IFS=$' \t\n'
        r+=("$s")
    done
    GOT="${r[*]}"; ERR="$(<"$TMPD/err")"
}

for c in TIfsThin.P TIfsThin.F TIfsCap.P TIfsCap.F kk158t.I kk158c.I; do
    kt_test_start "$c under an IFS of digits: its statuses arrive"
    statuses "$c"
    if [[ $GOT == '0 1 2 3 10 123' && -z $ERR ]]; then kt_test_pass ok
    else kt_test_fail "got [$GOT] stderr [$ERR]"; fi
done

# (a branch that this bash does not build is looked at as text: one row of the
# CI has funsubs, the other has not. The unit headers' `return $__kk_unit_rc`
# is the one of every unit, kbool-wide)
kt_test_start "kklass has no unquoted \`return \$...\`: three quoted ones in the templates of the static dispatchers, none elsewhere"
n='' q=0
for f in "$KKLASS_DIR"/*.sh; do
    while IFS= read -r line; do
        case $line in
            [[:space:]]*'#'*'return $'*|'#'*|*'return $__kk_unit_rc'*) ;;
            *'return $'*|*'return \$'*) n+="${f##*/}: $line; " ;;
            *'return \"\$__kk_status\"'*) q=$(( q + 1 )) ;;
        esac
    done < "$f"
done
if [[ -z $n && $q == 3 ]]; then kt_test_pass ok; else kt_test_fail "quoted $q, unquoted: $n"; fi

# ---------------------------------------------------------------------------
# a lazy class of a load image, first used under an IFS of digits
mkdir -p "$TMPD/u" "$TMPD/img"
KBOOL="$(cd "$KKLASS_DIR/.." && pwd)/kbool.sh"
cat > "$TMPD/u/kk158lazy.sh" <<'EOF'
kk.unit kk158lazy || return "$__kk_unit_rc"
kk.uses kklass_pascal || return
class TIfsLazyS
    public
        static func F
end
TIfsLazyS.F() { RESULT=v; return "$1"; }
build TIfsLazyS
class TIfsLazyI
    public
        var a
        proc Set
end
TIfsLazyI.Set() { a=$1; return "$2"; }
build TIfsLazyI
EOF
cat > "$TMPD/lazy.sh" <<'EOF'
source "$1" || exit 9
kk.image "$2" || exit 8
z=''; for c in TIfsLazyS TIfsLazyI; do if [[ -n ${_KKLASS_LAZY[$c]+x} ]]; then z+=lazy,; else z+=eager,; fi; done
IFS=0123456789
TIfsLazyS.F 3 >/dev/null; s="$?"
TIfsLazyI.new o; n="$?"
o.Set x 2; m="$?"
IFS=' '
echo "$z F $s new $n Set $m a $(o.a)"
EOF
# (dates: with `stat`, the default off Windows, a unit file written in this very
# second makes the second start write the image again: kkore 021)
lazy_start() {
    env -u KBOOL_CONFIG KBOOL_IMAGE="$1" KBOOL_IMAGE_LAZY=on KBOOL_IMAGE_DIR="$TMPD/img" KBOOL_IMAGE_CHECK=dates __KK_IMG_MINLOAD=0 \
        "$BASH" "$TMPD/lazy.sh" "$KBOOL" "$TMPD/u/kk158lazy.sh" 2>&1
}
GOT="$(lazy_start on >/dev/null; lazy_start on)"
kt_test_start "the first use of a lazy class (an image's second start) under an IFS of digits: the class loads, the statuses arrive"
if [[ $GOT == 'lazy,lazy, F 3 new 0 Set 2 a x' ]]; then kt_test_pass ok; else kt_test_fail "got [$GOT]"; fi

# ---------------------------------------------------------------------------
# a cache of the format before
cat > "$TMPD/c.kk" <<'EOF'
kk.uses kklass_pascal
class TIfsCkk
    public
        static func F
end
TIfsCkk.F() { RESULT=v; return "$1"; }
build TIfsCkk
EOF
cat > "$TMPD/ckk.sh" <<'EOF'
export KKLASS_CKK_DIR=$2/ckk
source "$1/kklass_autoload.sh"
c=$KKLASS_CKK_DIR/c.ckk.sh
case $3 in
    make) autoloadClasses "$2/c.kk" 2>/dev/null; echo "rc $? $(grep '^kk._ckk_format ' "$c")"
          sed -e 's/^kk._ckk_format 8$/kk._ckk_format 7/' -e 's/return "$__kk_status"/return $__kk_status/' "$c" > "$2/old7"
          cp "$2/old7" "$c"; grep -c 'return $__kk_status' "$c" ;;
    load) autoloadClasses "$2/c.kk" 2>"$2/e"; echo "rc $? $(grep -c 'cache format 7 is not' "$2/e") $(grep '^kk._ckk_format ' "$c")"
          IFS=0123456789; TIfsCkk.F 3 >/dev/null; s="$?"; IFS=' '; echo "F $s" ;;
    direct) source "$2/old7" 2>"$2/e"; echo "rc $? $(grep -c 'has cache format 7, this kklass reads format 8' "$2/e")"
          declare -F TIfsCkk.new >/dev/null && echo loaded || echo "not loaded" ;;
esac
EOF
ckk() { "$BASH" "$TMPD/ckk.sh" "$KKLASS_DIR" "$TMPD" "$1" 2>&1; }
kt_test_start "a compiled cache of format 7 (its dispatcher returns unquoted) is rebuilt by autoloadClasses, and refused when sourced directly"
GOT="$(ckk make; ckk load; ckk direct)"
if [[ $GOT == $'rc 0 kk._ckk_format 8\n1\nrc 0 1 kk._ckk_format 8\nF 3\nrc 1 1\nnot loaded' ]]; then kt_test_pass ok; else kt_test_fail "got [${GOT//$'\n'/|}]"; fi

kk158t.delete
kk158c.delete

kt_test_log "158_StaticStatusIfs.sh completed"
