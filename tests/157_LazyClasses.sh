#!/usr/bin/env bash
# LazyClasses (kklass/docs/dev/archive/LAZY_PLAN.md, option D, stage L0) — the loader
# of lazy classes: kk._lazy_reg CLASS PARENT TEXT_VAR [STUB...] registers a
# class whose eval text rides in a string variable, its stubs load it at the
# first use (ancestors first, an end mark, idempotent), and the hooks load it
# wherever kklass reads or writes a class's tables without an instance:
# declareClass / kk._build_class_runtime (a subclass, H4), kk.isAbstract (H5),
# _defineMethodType (H6), addSerializable, kk.class --forget, a compiled
# cache's class (its lazy parent); the unit forget and a cache's dump drop it
# (H8). §13-§19 are the L0 critic's cases: an eager parent that is no class,
# caches, a file sourced again, damage after the tables, set -e, a stub that
# outlives the load, a caller's local of a table's name.
#
# No image is needed: the helper lz_make turns a class that was just built
# into a lazy registration (its text = the class's variables but the parent
# scalar, its functions in the `declare -f` form, the end mark
# `__kk_lz_end=CLASS`; the "ga" form kkore's image writer emits: the variables of one
# attribute set in one `declare -g` statement, kklass.sh "Lazy classes").
#
# Most scenarios run twice in a fresh bash — MODE=eager (the classes as
# built) and MODE=lazy (the same classes made lazy right after the build) —
# and must print the same stdout, stderr and rc; lines starting with "L: "
# are printed in the lazy run only (the lazy states, d = loaded, p = not yet)
# and are checked on their own. §0 compares the state byte for byte: after a
# load, `declare -p` of every class variable and `declare -f` of every class
# function, and the kklass registries, are what the eager build left.
#
# Red before L0: kk._lazy_reg does not exist (lz_make fails), so every lazy
# run differs from its eager twin.

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "LazyClasses" "$(dirname "$0")" "$@"

KKLASS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KBOOL_ROOT="$(cd "$KKLASS_DIR/.." && pwd)"

TMPD="$(kt_fixture_tmpdir)"
TMPD="$(cd "$TMPD" && pwd)"
mkdir -p "$TMPD/home" "$TMPD/etc"

# ---------------------------------------------------------------------------
# The helper (sourced by every scenario)
cat > "$TMPD/lzlib.sh" <<'EOF'
# lz_vars CLASS — the caller's array __lz_v = CLASS's variables (CLASS_*), not
# those of a longer class name (CLASS_X_*) nor of an instance (CLASS_x_data /
# _class); sorted.
lz_vars() {
    local __lz_c=$1 __lz_n __lz_k __lz_s __kk_inst_cls __lz_skip
    local -a __lz_all=() __lz_cls=()
    eval '__lz_all=("${!'"$__lz_c"'_@}")'
    for __lz_k in "${!_KKLASS_CLASS_SOURCE[@]}" "${!_KKLASS_LAZY[@]}"; do
        [[ $__lz_k == "${__lz_c}_"* ]] && __lz_cls+=("$__lz_k")
    done
    __lz_v=()
    for __lz_n in "${__lz_all[@]}"; do
        __lz_skip=0
        for __lz_k in "${__lz_cls[@]}"; do
            [[ $__lz_n == "${__lz_k}_"* ]] && __lz_skip=1
        done
        case $__lz_n in
            *_data|*_class)
                __lz_s=${__lz_n%_data}; __lz_s=${__lz_s%_class}
                kk._live_instance "$__lz_s" && __lz_skip=1 ;;
        esac
        (( __lz_skip )) || __lz_v+=("$__lz_n")
    done
}
# lz_fns CLASS — the caller's array __lz_f = CLASS.*, __kkm.CLASS.*, __kkc.CLASS; sorted.
lz_fns() {
    __lz_f=()
    mapfile -t __lz_f < <(compgen -A function "$1."; compgen -A function "__kkm.$1."; declare -F "__kkc.$1" || :)
}
# lz_make CLASS [STUB...] — the built CLASS becomes a lazy registration: its
# text (its variables but the parent scalar in the `declare -g` forms of
# kklass.sh "Lazy classes", its functions, the end mark) in
# __kk_lz_CLASS, its variables (but the parent scalar) and functions unset,
# then kk._lazy_reg CLASS PARENT __kk_lz_CLASS STUB... (no STUB: every CLASS.*
# function; `-`: kk._lazy_reg's default). rc of kk._lazy_reg.
lz_make() {
    local __lz_c=$1 __lz_n __lz_a __lz_t="" __lz_q __lz_k __lz_x __lz_p __lz_cr __lz_e=""
    shift
    local -a __lz_v=() __lz_f=() __lz_s=() __lz_go=()
    local -A __lz_g=()
    lz_vars "$__lz_c"
    lz_fns "$__lz_c"
    __lz_p=${__lz_c}_parent_class
    __lz_p=${!__lz_p-}
    # the "ga" form: the variables of one attribute set in one `declare -g`
    # statement (a caller's local of a name is skipped); an array that holds
    # a CR on its own, `declare -g<attrs> N=()` + element lines (__lz_e)
    for __lz_n in "${__lz_v[@]}"; do
        [[ $__lz_n == "${__lz_c}_parent_class" ]] && continue
        __lz_a=${!__lz_n@a}
        if [[ $__lz_a == *[aA]* ]]; then
            local -n __lz_r=$__lz_n
            __lz_x="" __lz_cr=0
            for __lz_k in "${!__lz_r[@]}"; do
                [[ $__lz_k${__lz_r[$__lz_k]} == *$'\r'* ]] && __lz_cr=1
                printf -v __lz_q ' [%q]=%q' "$__lz_k" "${__lz_r[$__lz_k]}"
                __lz_x+=$__lz_q
            done
            if (( __lz_cr )); then
                __lz_e+="declare -g$__lz_a $__lz_n=()"$'\n'
                for __lz_k in "${!__lz_r[@]}"; do
                    printf -v __lz_q '%s[%q]=%q' "$__lz_n" "$__lz_k" "${__lz_r[$__lz_k]}"
                    __lz_e+=$__lz_q$'\n'
                done
                unset -n __lz_r
                continue
            fi
            __lz_q=" $__lz_n=(${__lz_x# })"
            unset -n __lz_r
        elif [[ -n ${!__lz_n+x} ]]; then
            printf -v __lz_q ' %s=%q' "$__lz_n" "${!__lz_n}"
        else
            __lz_q=" $__lz_n"
        fi
        [[ -n ${__lz_g[x$__lz_a]+x} ]] || __lz_go+=("x$__lz_a")
        __lz_g[x$__lz_a]+=$__lz_q
    done
    for __lz_k in "${__lz_go[@]}"; do
        __lz_t+="declare -g${__lz_k#x}${__lz_g[$__lz_k]}"$'\n'
    done
    __lz_t+=$__lz_e
    for __lz_n in "${__lz_f[@]}"; do
        kk._fn_text "$__lz_n" __lz_x || return 9
        kk._fn_text_cr __lz_x || :
        __lz_t+=$__lz_x$'\n'
        [[ $__lz_n == "$__lz_c".* ]] && __lz_s+=("${__lz_n#"$__lz_c".}")
    done
    __lz_t+="__kk_lz_end=$__lz_c"$'\n'
    for __lz_n in "${__lz_v[@]}"; do
        [[ $__lz_n == "${__lz_c}_parent_class" ]] || unset -v "$__lz_n"
    done
    unset -f "${__lz_f[@]}"
    declare -g "__kk_lz_$__lz_c=$__lz_t"
    if (( $# )); then
        [[ $1 == - ]] && set --
        kk._lazy_reg "$__lz_c" "$__lz_p" "__kk_lz_$__lz_c" "$@"
    else
        kk._lazy_reg "$__lz_c" "$__lz_p" "__kk_lz_$__lz_c" "${__lz_s[@]}"
    fi
}
# lz_state CLASS... — `declare -p` of every class variable, `declare -f` of
# every class function, the kklass registries (not _KKLASS_LAZY): stdout.
lz_state() {
    local __lz_c __lz_n
    local -a __lz_v=() __lz_f=()
    for __lz_c in "$@"; do
        lz_vars "$__lz_c"
        lz_fns "$__lz_c"
        echo "== $__lz_c"
        for __lz_n in "${__lz_v[@]}"; do declare -p "$__lz_n"; done
        for __lz_n in "${__lz_f[@]}"; do declare -f "$__lz_n"; done
    done
    echo "== registries"
    declare -p _KKLASS_CLASS_SITE _KKLASS_CLASS_SOURCE _KKLASS_TAKEN _KKLASS_CLASS_CKK _KKLASS_DECL_SITE _KKLASS_GEN
}
EOF

# The family every scenario starts from: Pascal TBase (constructor, methods,
# static var + proc) <- Pascal TMid (overrides with `inherited`,
# destructor, the constructor inherited) <- defineClass TLeaf (a constructor
# chaining with parent.constructor, a method, a static method); Pascal
# abstract TAbs <- TBase; serializable TPt.
cat > "$TMPD/fam.sh" <<'EOF'
source "$KKLASS_DIR/kklass.sh" || exit 9
source "$KKLASS_DIR/kklass_pascal.sh" || exit 9
source "$KKLASS_DIR/kklass_serializable.sh" || exit 9
source "$TMPD/lzlib.sh" || exit 9
lzinfo() { if [[ $MODE == lazy ]]; then echo "L: $*"; fi; }
lzst() { local c x s=""; for c in "$@"; do x=${_KKLASS_LAZY[$c]-}; s+=" $c=${x:0:1}${_KKLASS_LAZY_DONE[$c]+d}"; done; lzinfo "${s# }"; }
lz_all() { if [[ $MODE == lazy ]]; then local c; for c in "$@"; do lz_make "$c" || echo "lz_make $c: rc $?"; done; fi; }
FAM="TBase TMid TLeaf TAbs TPt"
class TBase
    public
        var Name
        constructor Create
        proc Hello
        func Get
        proc Draw
        static var Count
        static proc Bump
end
TBase.Create() { Name=${1:-anon}; echo "TBase.Create($*)"; }
TBase.Hello() { echo "TBase.Hello name=$Name args=$*"; return 3; }
TBase.Get() { RESULT="got:$Name"; }
TBase.Draw() { echo "TBase.Draw"; }
TBase.Bump() { Count=$(( ${Count:-0} + 1 )); echo "Bump $Count args=$*"; return 5; }
build TBase
class TMid : TBase
    public
        var Extra
        override proc Hello
        override proc Draw
        destructor Done
end
TMid.Hello() { echo "TMid.Hello"; inherited Hello "$@"; }
TMid.Draw() { echo "TMid.Draw"; inherited Draw; }
TMid.Done() { echo "TMid.Done $Name"; }
build TMid
defineClass TLeaf TMid property Tag \
    constructor 'Tag=leaf; echo "TLeaf ctor[$*]"; parent.constructor "$@"' \
    method foo 'echo "TLeaf.foo $* name=$Name tag=$Tag"; return 4' \
    static_method sm 'echo "TLeaf.sm $*"; return 6'
class TAbs : TBase
    public
        abstract func Area
end
build TAbs
defineSerializableClass TPt "" ":" string property x property y
EOF

# run NAME MODE — $TMPD/NAME.sh in a fresh bash (cwd $TMPD, no user config):
# OUT, ERR, RC.
run() {
    ( cd "$TMPD" && env -u KBOOL_CONFIG -u KBOOL_HOME -u USERPROFILE -u ProgramData -u PROGRAMDATA \
        -u KKLASS_CKK_DIR -u KK_UNIT_DIR -u VERBOSE_KKLASS \
        HOME="$TMPD/home" __KK_CFG_ETC="$TMPD/etc" \
        KKLASS_DIR="$KKLASS_DIR" TMPD="$TMPD" MODE="$2" \
        "$BASH" "$TMPD/$1.sh" >"$TMPD/$1.$2.out" 2>"$TMPD/$1.$2.err" ); RC=$?
    OUT="$(<"$TMPD/$1.$2.out")"; ERR="$(<"$TMPD/$1.$2.err")"
}
# pair TITLE NAME WANT_OUT WANT_L — run NAME eager and lazy: the same stdout
# (without the L: lines), stderr and rc; the eager stdout is WANT_OUT (when
# given), the lazy L: lines are WANT_L.
pair() {
    local t=$1 n=$2 wo=$3 wl=$4 eo ee er lo ll
    kt_test_start "$t"
    run "$n" eager; eo=$OUT ee=$ERR er=$RC
    run "$n" lazy
    lo=$(grep -v '^L: ' "$TMPD/$n.lazy.out")
    ll=$(grep '^L: ' "$TMPD/$n.lazy.out")
    if [[ $eo != "$lo" || $ee != "$ERR" || $er != "$RC" ]]; then
        kt_test_fail "eager/lazy differ: rc $er/$RC; out '${eo//$'\n'/|}' / '${lo//$'\n'/|}'; err '${ee//$'\n'/|}' / '${ERR//$'\n'/|}'"
    elif [[ -n $wo && $eo != "$wo" ]]; then
        kt_test_fail "out '${eo//$'\n'/|}' want '${wo//$'\n'/|}' (err '${ee//$'\n'/|}')"
    elif [[ $ll != "$wl" ]]; then
        kt_test_fail "lazy states '${ll//$'\n'/|}' want '${wl//$'\n'/|}'"
    else
        kt_test_pass "ok"
    fi
}
check() {   # TITLE WANT GOT
    kt_test_start "$1"
    if [[ "$3" == "$2" ]]; then kt_test_pass "ok"; else kt_test_fail "got '${3//$'\n'/|}' want '${2//$'\n'/|}'"; fi
}

# ===========================================================================
# §0 the state after a load is the eager build's, byte for byte
# ===========================================================================
cat > "$TMPD/S0.sh" <<'EOF'
source "$TMPD/fam.sh"
defineClass TCr "" property p method m $'echo "a\rb:$p"'     # a CR in a body (a %q / kk._fn_text_cr text)
e=$(lz_state $FAM TCr)
lz_all $FAM TCr
s=""; for c in $FAM; do v=${c}_class_methods; s+="${!v+$c} "; done; echo "tables left:[$s]"
declare -F TBase.new TBase.Bump TLeaf.sm TPt.new >/dev/null && echo "stubs: yes"
echo "parent scalars: ${TMid_parent_class}/${TLeaf_parent_class}/${TBase_parent_class}"
lzst $FAM
s=""; for c in $FAM; do kk._lazy_need "$c"; s+=" $c=$?"; done; echo "need:$s"
kk._lazy_need TCr || echo "TCr failed"
l=$(lz_state $FAM TCr)
if [[ $e == "$l" ]]; then echo same; else echo DIFF; diff <(echo "$e") <(echo "$l") | head -20; fi
s=""; for c in $FAM; do v=__kk_lz_$c; s+="${!v+$c} "; done; echo "texts left:[$s]"
lzst $FAM
kk._lazy_need TBase; echo "again=$?"
EOF
kt_test_start "0.1 after kk._lazy_need of each class (one with a CR in a method body), declare -p of every class variable, declare -f of every class function and the registries equal the eager build's; texts unset, done-flags set"
run S0 lazy
want='tables left:[     ]
stubs: yes
parent scalars: TBase/TMid/
L: TBase=p TMid=p TLeaf=p TAbs=p TPt=p
need: TBase=0 TMid=0 TLeaf=0 TAbs=0 TPt=0
same
texts left:[     ]
L: TBase=d TMid=d TLeaf=d TAbs=d TPt=d
again=0'
if [[ $OUT == "$want" && -z $ERR && $RC == 0 ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$RC out='${OUT//$'\n'/|}' err='${ERR//$'\n'/|}'"; fi

# ===========================================================================
# §1 the stubs: a first call loads and calls again with every argument and rc
# ===========================================================================
cat > "$TMPD/S1.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf TPt
if [[ $MODE == lazy ]]; then lz_make TAbs -; fi
lzst TBase TMid TLeaf TAbs
TLeaf.sm 1 "2 3"; echo "sm rc=$?"
lzst TBase TMid TLeaf
TBase.Bump x; echo "bump rc=$?"
TLeaf.new l1 a "b c"; echo "new rc=$?"
l1.Hello x; echo "hello rc=$?"
l1.foo 1; echo "foo rc=$?"
l1.Draw
l1.Get; echo " get rc=$?"
l1.delete
TAbs.new a1; echo "abs rc=$?"
lzst TAbs
declare -F TAbs.Bump >/dev/null && echo "TAbs.Bump: defined"
TPt.new p; p.x = 1; p.y = "2 3"; p.toString
EOF
pair "1.1 first use through a static method stub (rc 6 passed through), then .new with arguments, the constructor chain (TLeaf -> TMid's inherited -> TBase.Create), inherited methods, the destructor; the default stubs (.new of an abstract class refuses as eagerly); TPt" S1 \
'TLeaf.sm 1 2 3sm rc=6
Bump 1 args=xbump rc=5
TLeaf ctor[a b c]
TBase.Create(a b c)
new rc=0
TMid.Hello
TBase.Hello name=a args=x
hello rc=3
TLeaf.foo 1 name=a tag=leaf
foo rc=4
TMid.Draw
TBase.Draw
 get rc=0
abs rc=1
TAbs.Bump: defined
TPt:1:2 3' \
'L: TBase=p TMid=p TLeaf=p TAbs=p
L: TBase=d TMid=d TLeaf=d
L: TAbs=d'

# ===========================================================================
# §2 ancestors first; a load of a parent loads none of its descendants
# ===========================================================================
cat > "$TMPD/S2.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
if [[ $MODE == lazy ]]; then
    for c in TBase TMid TLeaf; do
        v=__kk_lz_$c
        printf -v "$v" '%s' "${!v%"__kk_lz_end=$c"$'\n'}LZ_ORDER+=\" $c\""$'\n'"__kk_lz_end=$c"$'\n'
    done
fi
kk._lazy_need TMid; lzinfo "need TMid=$? order=$LZ_ORDER"
lzst TBase TMid TLeaf
TLeaf.new l q; l.foo
lzinfo "order=$LZ_ORDER"
EOF
pair "2.1 kk._lazy_need TMid loads TBase then TMid, not TLeaf; TLeaf.new then loads TLeaf alone" S2 \
'TLeaf ctor[q]
TBase.Create(q)
TLeaf.foo  name=q tag=leaf' \
'L: need TMid=0 order= TBase TMid
L: TBase=d TMid=d TLeaf=p
L: order= TBase TMid TLeaf'

# ===========================================================================
# §3 callers with set -e, set -u, nocasematch, a readonly LC_ALL (H17)
# ===========================================================================
cat > "$TMPD/S3.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
set -eua
shopt -s nocasematch
readonly LC_ALL=C
TLeaf.new l1 x
l1.Hello y || echo "hello rc=$?"
l1.foo || echo "foo rc=$?"
echo "flags=${-//[!eua]/} ncm=$(shopt -q nocasematch && echo on || echo off) exported=[${TLeaf_constructor_body@a}${TBase_method_body_Hello@a}${TLeaf_parent_class@a}]"
lzst TBase TMid TLeaf
kk.isAbstract TLeaf || echo "abs=$?"
echo end
EOF
pair "3.1 set -eua + nocasematch + readonly LC_ALL: the load runs, the caller's options are back afterwards; no class table is exported (set -a is off for the load)" S3 \
'TLeaf ctor[x]
TBase.Create(x)
TMid.Hello
TBase.Hello name=x args=y
hello rc=3
TLeaf.foo  name=x tag=leaf
foo rc=4
flags=aeu ncm=on exported=[]
abs=1
end' \
'L: TBase=d TMid=d TLeaf=d'

# ===========================================================================
# §4 a load in a subshell is lost with it; the parent loads again (H15)
# ===========================================================================
cat > "$TMPD/S4.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
( TLeaf.new s1 a; s1.foo; lzst TBase TMid TLeaf )
lzst TBase TMid TLeaf
lzinfo "text=${__kk_lz_TLeaf+kept}"
x=$(TLeaf.new s2 b; s2.foo q); echo "captured=[${x//$'\n'/|}]"
lzst TLeaf
TLeaf.new p1 c; p1.foo z
lzst TBase TMid TLeaf
lzinfo "text=${__kk_lz_TLeaf+kept}"
EOF
pair "4.1 ( TLeaf.new ) and \$( ) load in the child only; the parent's text stays and its own first use loads" S4 \
'TLeaf ctor[a]
TBase.Create(a)
TLeaf.foo  name=a tag=leaf
captured=[TLeaf ctor[b]|TBase.Create(b)|TLeaf.foo q name=b tag=leaf]
TLeaf ctor[c]
TBase.Create(c)
TLeaf.foo z name=c tag=leaf' \
'L: TBase=d TMid=d TLeaf=d
L: TBase=p TMid=p TLeaf=p
L: text=kept
L: TLeaf=p
L: TBase=d TMid=d TLeaf=d
L: text='

# ===========================================================================
# §5 forget, then rebuild (H8)
# ===========================================================================
printf '%s\n' 'defineClass TF "" property a method m "echo \"m:\$a $TF_V\""' > "$TMPD/cls_f.sh"
cat > "$TMPD/S5a.sh" <<'EOF'
source "$TMPD/fam.sh"
TF_V=v1; source "$TMPD/cls_f.sh"
lz_all TF
kk.class --forget TF; echo "forget=$?"
lzst TF
TF.new f1; f1.a = 1; f1.m
TF_V=v2; source "$TMPD/cls_f.sh"; echo "resourced=$?"
TF.new f2; f2.a = 2; f2.m
kk._lazy_need TF; lzinfo "need=$?"
EOF
pair "5.1 kk.class --forget of a lazy class loads it first (it keeps working until its rebuild); the next source rebuilds it" S5a \
'forget=0
m:1 v1
resourced=0
m:2 v2' \
'L: TF=
L: need=2'

mkdir -p "$TMPD/lzu"
cat > "$TMPD/lzu/lzu.sh" <<'EOF'
[[ ${__KK_UNITS[@]@a} == A* ]] || source "$KKLASS_DIR/../kbool.sh" || return
kk.unit lzu || return $__kk_unit_rc
kk.uses kklass || return
defineClass TU "" property a method m "echo \"m:\$a $LZU_V\""
EOF
cat > "$TMPD/S5b.sh" <<'EOF'
source "$TMPD/fam.sh"
LZU_V=v1; kk.uses ./lzu/lzu.sh; echo "uses=$?"
lz_all TU
lzst TU
kk.unit --forget lzu; echo "forget=$?"
lzinfo "entry=${_KKLASS_LAZY[TU]+kept} stub=$(declare -F TU.new || echo none) text=${__kk_lz_TU+kept}"
LZU_V=v2; kk.uses ./lzu/lzu.sh; echo "uses=$?"
TU.new u; u.a = 1; u.m
kk.isAbstract TU; echo "abs=$?"
kk._lazy_need TU; lzinfo "need=$?"
EOF
pair "5.2 kk.unit --forget drops a lazy class not loaded yet (text, stubs, entry): the unit's next load rebuilds it and no old text is evaluated over it" S5b \
'uses=0
forget=0
uses=0
m:1 v2
abs=1' \
'L: TU=p
L: entry= stub=none text=
L: need=2'

# ===========================================================================
# §6 kk.isAbstract and kk.derivesFrom on lazy classes (H5)
# ===========================================================================
cat > "$TMPD/S6.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf TAbs
kk.derivesFrom TLeaf TBase; echo "d1=$?"
kk.derivesFrom TBase TLeaf; echo "d2=$?"
kk.derivesFrom TAbs TMid; echo "d3=$?"
lzst TBase TMid TLeaf TAbs
kk.isAbstract TAbs; echo "a1=$?"
lzst TBase TMid TLeaf TAbs
kk.isAbstract TLeaf; echo "a2=$?"
kk.isAbstract TNone; echo "a3=$?"
lzst TBase TMid TLeaf TAbs
EOF
pair "6.1 derivesFrom answers from the eager parent scalars without a load; isAbstract loads the class (and its ancestors), silently" S6 \
'd1=0
d2=1
d3=1
a1=0
a2=1
a3=2' \
'L: TBase=p TMid=p TLeaf=p TAbs=p
L: TBase=d TMid=p TLeaf=p TAbs=d
L: TBase=d TMid=d TLeaf=d TAbs=d'

# ===========================================================================
# §7 a subclass of a lazy parent: Pascal, raw kk._build_class_runtime,
#    defineClass (H4) — the subclass's state is the eager one's
# ===========================================================================
cat > "$TMPD/S7.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf TAbs
class TKid : TMid
    public
        var K
        override proc Draw
end
TKid.Draw() { echo "TKid.Draw"; inherited Draw; }
build TKid; echo "build=$?"
lzst TBase TMid TLeaf TAbs
kk._build_class_runtime TKid3 TLeaf method baz 'echo "baz $*"; $this.foo inner'; echo "raw=$?"
lzst TLeaf TAbs
defineClass TKid2 TAbs method Area 'RESULT=42'; echo "def=$?"
lzst TAbs
kk.isAbstract TKid2; echo "abs2=$?"
lz_state TKid TKid2 TKid3 | cksum
TKid.new k1 kname; k1.Hello h; k1.Draw; k1.delete
TKid3.new k3 c; k3.baz 1
TKid2.new k2 n; k2.Area; echo; k2.Hello
EOF
pair "7.1 Pascal TKid : TMid, raw TKid3 : TLeaf, defineClass TKid2 : TAbs, each parent lazy until then: inherited methods, constructor and destructor, abstract resolved; the three subclasses' state equals the eager build's (cksum)" S7 '' \
'L: TBase=d TMid=d TLeaf=p TAbs=p
L: TLeaf=d TAbs=p
L: TAbs=d'
kt_test_start "7.2 (the eager output of 7.1, for the record)"
want_tail='TBase.Create(kname)
TMid.Hello
TBase.Hello name=kname args=h
TKid.Draw
TMid.Draw
TBase.Draw
TMid.Done kname
baz 1
TLeaf.foo inner name= tag=

TBase.Hello name= args='
got=$(sed -n '/^[0-9][0-9]* [0-9]*$/,$p' "$TMPD/S7.eager.out" | tail -n +2)
head=$(sed -n '1,/^abs2=/p' "$TMPD/S7.eager.out")
if [[ $got == "$want_tail" && $head == $'build=0\nraw=0\ndef=0\nabs2=1' ]]; then kt_test_pass "ok"; else kt_test_fail "head='${head//$'\n'/|}' tail='${got//$'\n'/|}'"; fi

# ===========================================================================
# §8 defineMethod on a lazy class, and on the ancestor of lazy descendants
#    (they count as built earlier: the warning names them) (H6)
# ===========================================================================
cat > "$TMPD/S8.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf TAbs
defineMethod TBase newm 'echo "newm $*"'; echo "dm1=$?"
lzst TBase TMid TLeaf TAbs
TBase.new b0; b0.newm 0
TMid.new m1; m1.newm 1 2>/dev/null; echo "mid newm rc=$?"
defineMethod TLeaf extra 'echo "extra $* $Tag"'; echo "dm2=$?"
lzst TLeaf
TLeaf.new l1; l1.extra 3
EOF
kt_test_start "8.0 (the warnings of 8.1 name both lazy subclasses)"
run S8 lazy
w=$(grep -c "was built earlier and does not pick up this change" <<<"$ERR"); w2=$(grep -c "subclass 'TMid'\|subclass 'TAbs'" <<<"$ERR")
if [[ $w == 2 && $w2 == 2 ]]; then kt_test_pass "ok"; else kt_test_fail "err='${ERR//$'\n'/|}'"; fi
pair "8.1 defineMethod TBase loads TBase only; TMid / TAbs stay lazy and keep their copy (TMid lacks newm, as eagerly); defineMethod TLeaf loads TLeaf first" S8 \
'dm1=0
TBase.Create()
newm 0
TBase.Create()
mid newm rc=127
dm2=0
TLeaf ctor[]
TBase.Create()
extra 3 leaf' \
'L: TBase=d TMid=p TLeaf=p TAbs=p
L: TLeaf=d'

# ===========================================================================
# §9 loadObjects / addSerializable on a lazy class (H9, H19)
# ===========================================================================
cat > "$TMPD/S9.sh" <<'EOF'
source "$TMPD/fam.sh"
defineClass TS "" property a property b
lz_all TPt TS
printf '%s\n' 'TPt:1:2' 'TPt:3:4 5' > "$TMPD/pts.$MODE"
loadObjects "$TMPD/pts.$MODE" TPt arr; echo "load=$? n=${#arr[@]}"
for o in "${arr[@]}"; do "$o.toString"; done
lzst TPt TS
addSerializable TS; echo "add=$?"
lzst TS
TS.new s; s.a = 1; s.b = 2; s.toString
EOF
pair "9.1 loadObjects of a lazy TPt (declare -F TPt.new sees the stub, .new loads); addSerializable of a lazy TS loads it" S9 \
'load=0 n=2
TPt:1:2
TPt:3:4 5
add=0
TS:1:2' \
'L: TPt=d TS=p
L: TS=d'

# ===========================================================================
# §10 a damaged text: rc != 0 and a message, the shell survives, no half class
# ===========================================================================
cat > "$TMPD/S10a.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
__kk_lz_TLeaf=${__kk_lz_TLeaf%"__kk_lz_end=TLeaf"$'\n'}
TLeaf.new l1; echo "new=$?"
echo alive
TLeaf.sm; echo "sm=$?"
kk.isAbstract TLeaf; echo "abs=$?"
lzst TBase TMid TLeaf
declare -F TLeaf.new >/dev/null && echo "stub kept"
echo "tables=${TLeaf_class_methods[*]+left}"
defineMethod TLeaf x 'echo'; echo "dm=$?"
VERBOSE_KKLASS=debug kk._lazy_need TLeaf; echo "need=$?"
EOF
cat > "$TMPD/S10a0.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
t=$__kk_lz_TLeaf; s=${_KKLASS_LAZY[TLeaf]##*$'\x1f'}
kk._lazy_drop TLeaf
__kk_lz_TLeaf=${t%"__kk_lz_end=TLeaf"$'\n'}
VERBOSE_KKLASS=debug kk._lazy_reg TLeaf TMid __kk_lz_TLeaf $s; echo "reg=$?"
echo "entry=[${_KKLASS_LAZY[TLeaf]-}] stub=$(declare -F TLeaf.new || echo none)"
TLeaf.new l1 2>/dev/null; echo "new=$?"
__kk_lz_TLeaf=$t
kk._lazy_reg TLeaf TMid __kk_lz_TLeaf $s; echo "reg=$?"
TLeaf.new l1 >/dev/null; echo "new=$? ${_KKLASS_LAZY_DONE[TLeaf]-}"
EOF
kt_test_start "10.1 a text without its end mark is refused by kk._lazy_reg (rc 2, a debug line that says why; the check moved there from every load, L4a): nothing registered, no stub; the whole text registers and loads"
run S10a0 lazy
want_out='reg=2
entry=[] stub=none
new=127
reg=0
new=0 1'
if [[ $OUT == "$want_out" && $ERR == "kk._lazy_reg TLeaf: its text '__kk_lz_TLeaf' has no end mark (cut or damaged)" && $RC == 0 ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$RC out='${OUT//$'\n'/|}' err='${ERR//$'\n'/|}'"; fi

kt_test_start "10.1b a text cut after its registration (its end mark gone): evaluated up to the cut, the end mark not executed — every use fails with a message that says why (rc 1), the shell goes on, the class is failed (f), not a class (no method table: no half-built class), its stubs back, its ancestors are loaded"
run S10a lazy
m="kklass: class TLeaf cannot be loaded: an earlier load of it failed"
want_err="$m
$m
defineMethod: Class 'TLeaf' does not exist
kklass: lazy class TLeaf not loaded: an earlier load of it failed"
want_out='new=1
alive
sm=1
abs=2
L: TBase=d TMid=d TLeaf=f
stub kept
tables=
dm=1
need=1'
m0="kklass: class TLeaf cannot be loaded: the eval of its text stopped before the end mark"
if [[ $OUT == "$want_out" && $ERR == "$m0"$'\n'"$want_err" && $RC == 0 ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$RC out='${OUT//$'\n'/|}' err='${ERR//$'\n'/|}'"; fi

cat > "$TMPD/S10b.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
__kk_lz_TMid=${__kk_lz_TMid/$'\n'declare -g/$'\n'if then fi$'\n'declare -g}
VERBOSE_KKLASS=debug TMid.new m 2>"$TMPD/S10b.dbg"; echo "new=$?"
lzst TBase TMid TLeaf
echo "tables=${TMid_class_methods[*]+left} stub=$(declare -F TMid.new)"
kk.isAbstract TMid; echo "abs=$?"
TLeaf.new l; echo "leaf=$?"
lzst TMid TLeaf
class TK : TMid
    public
        var a
        proc P
end
TK.P() { echo P; }
build TK; echo "build=$?"
declare -F TK.new >/dev/null || echo "no TK"
defineClass TK2 TMid property a; echo "def=$?"
kk._build_class_runtime TK3 TMid property a; echo "raw=$?"
echo alive
EOF
kt_test_start "10.2 an eval that stops on the way (a syntax error inside, the end mark intact): rc 1 + message, the stubs are back, the method table unset (not a class); a descendant fails too and stays registered; a subclass of it (Pascal, defineClass, raw) is refused"
run S10b lazy
dbg="$(<"$TMPD/S10b.dbg")"
m0="kklass: class TMid cannot be loaded: the eval of its text failed (rc "
m="kklass: class TMid cannot be loaded: an earlier load of it failed"
want_out='new=1
L: TBase=d TMid=f TLeaf=p
tables= stub=TMid.new
abs=2
leaf=1
L: TMid=f TLeaf=p
build=1
no TK
def=1
raw=1
alive'
bad=""
[[ $OUT == "$want_out" ]] || bad+=" out"
[[ $dbg == *"kklass: lazy class TMid not loaded: the eval of its text failed (rc "*") or stopped before the end mark"* && $dbg == *"$m0"* ]] || bad+=" dbg"
[[ $(grep -c "^$m\$" <<<"$ERR") == 3 ]] || bad+=" msgs"
[[ $ERR == *"kklass: class TLeaf cannot be loaded: its parent TMid could not be loaded"* && $ERR == *"kk._build_class_runtime: class 'TK3' not built: its parent class 'TMid' cannot be loaded"* ]] || bad+=" err"
[[ $ERR != *"build: "* && $ERR != *"command not found"* ]] || bad+=" swallow"
if [[ -z $bad && $RC == 0 ]]; then kt_test_pass "ok"; else kt_test_fail "bad:$bad rc=$RC out='${OUT//$'\n'/|}' err='${ERR//$'\n'/|}' dbg='${dbg//$'\n'/|}'"; fi

cat > "$TMPD/S10c.sh" <<'EOF'
source "$TMPD/fam.sh"
__kk_lz_TX=$'\n__kk_lz_end=TX\n' __kk_lz_TY=$'\n__kk_lz_end=TY\n'
kk._lazy_reg TX TY __kk_lz_TX; kk._lazy_reg TY TX __kk_lz_TY
TX.new x 2>/dev/null; echo "loop=$?"
lzst TX TY
echo alive
EOF
T103="10.3 a parent loop fails (rc 1, both stay registered) instead of recursing"
run S10c lazy
check "$T103" $'loop=1\nL: TX=p TY=p\nalive' "$OUT"

# ===========================================================================
# §11 the parse options of the registration (H17): a body with extglob
#     syntax loads after the caller turned extglob off
# ===========================================================================
cat > "$TMPD/S11.sh" <<'EOF'
source "$TMPD/fam.sh"
shopt -s extglob
defineClass TGlob "" method pick 'case $1 in @(a|b)) echo "ab:$1" ;; *) echo "other:$1" ;; esac'
lz_all TGlob
shopt -u extglob
TGlob.new g; g.pick a
echo "extglob=$(shopt -q extglob && echo on || echo off)"
lzst TGlob
shopt -s extglob
g.pick a; g.pick z
EOF
pair "11.1 extglob on at registration, off at the first use: the text parses, extglob is off again afterwards (the body then matches as an eager one: literally with extglob off, as the pattern with it on)" S11 \
'other:a
extglob=off
ab:a
other:z' \
'L: TGlob=d'

# ===========================================================================
# §12 kk._lazy_reg itself
# ===========================================================================
cat > "$TMPD/S12.sh" <<'EOF'
source "$TMPD/fam.sh"
v=$'TR.new() { echo "real TR.new $*"; return 7; }\n__kk_lz_end=TR\n'
kk._lazy_reg 'T R' "" v; echo "r1=$?"
kk._lazy_reg TR "" nosuchvar; echo "r2=$?"
kk._lazy_reg TR "" v 'a.b'; echo "r3=$?"
kk._lazy_reg TR "bad name" v; echo "r4=$?"
kk._lazy_reg TBase "" v; echo "r5=$?"
shopt -s nocasematch
kk._lazy_reg TR TBase v; echo "r6=$?"
shopt -u nocasematch
echo "parent=$TR_parent_class stubs=[$(declare -F TR.new TR.constructor TR.__decl_new_impl | tr "\n" " ")]"
kk._lazy_reg TR TBase v; echo "r7=$?"
kk._lazy_need TNope; echo "n1=$?"; kk._lazy_need TBase; echo "n2=$?"; kk._lazy_need 'a b'; echo "n3=$?"
kk.derivesFrom TR TBase; echo "d=$? [${_KKLASS_LAZY[TR]:0:1}] [${_KKLASS_LAZY[TBase]:0:1}]"
TR.new a "b c"; echo "rc=$?"
echo "after: [${_KKLASS_LAZY[TR]-}] ${_KKLASS_LAZY_DONE[TR]-} v=${v+kept} $(declare -F TR.constructor TR.__decl_new_impl || echo gone)"
TR.new d; echo "rc=$?"
EOF
T121="12.1 kk._lazy_reg: malformed calls rc 2, a built or already lazy class rc 1; the parent scalar and the default stubs (new constructor __decl_new_impl); a stub re-calls the real function with its arguments and passes its rc (7); stubs the text does not define are gone after the load; a loaded class has no entry, its done-flag"
run S12 lazy
check "$T121" 'r1=2
r2=2
r3=2
r4=2
r5=1
r6=0
parent=TBase stubs=[TR.new TR.constructor TR.__decl_new_impl ]
r7=1
n1=2
n2=2
n3=2
d=0 [p] []
real TR.new a b c
rc=7
after: [] 1 v= gone
real TR.new d
rc=7' "$OUT"

# ===========================================================================
# §13 an eager parent that is no class (forgotten) fails the load of a lazy
#     child; it stays registered (L0 critic, finding 1)
# ===========================================================================
cat > "$TMPD/S13.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
kk._unit_forget_class TMid; echo "forget=$?"
TMid.new m q 2>/dev/null; echo "mid new=$?"
TLeaf.new l q; echo "leaf new=$?"
lzst TBase TMid TLeaf
echo "leaf tables=${TLeaf_class_methods[*]+left} stub=$(declare -F TLeaf.new)"
kk.isAbstract TLeaf; echo "abs=$?"
echo alive
EOF
T131="13.1 the unit forget of a lazy TMid not loaded drops it; TLeaf.new then fails (rc 1, the message names the reason: its parent is no class), no half class, TLeaf stays registered"
run S13 lazy
check "$T131" $'forget=0\nmid new=127\nleaf new=1\nL: TBase=p TMid= TLeaf=p\nleaf tables= stub=TLeaf.new\nabs=2\nalive|kklass: class TLeaf cannot be loaded: its parent TMid is not a class (forgotten?)' "$OUT|$ERR"

# ===========================================================================
# §14 a compiled cache's class whose parent is lazy (finding 2); a cache over a
#     lazy class registered without a site (finding MEDIUM 3, kk._ckk_class)
# ===========================================================================
printf '%s\n' 'defineClass TP "" property a constructor '"'"'a=init; echo "TP ctor"'"'"' method hi '"'"'echo "hi $a"'"'" > "$TMPD/p2base.sh"
printf '%s\n' 'source "$TMPD/p2base.sh"' 'defineClass TC TP method own '"'"'echo "own $a"'"'" > "$TMPD/p2child.kk"
cat > "$TMPD/C0.sh" <<'EOF'
bash "$KKLASS_DIR/kklass_compiler.sh" "$TMPD/p2child.kk" "$TMPD/p2child.ckk.sh" >/dev/null || echo "compile failed"
bash "$KKLASS_DIR/kklass_compiler.sh" "$TMPD/p2base.sh" "$TMPD/p2base.ckk.sh" >/dev/null || echo "compile failed"
grep -c '^kk._ckk_built T[CP]$' "$TMPD/p2child.ckk.sh" "$TMPD/p2base.ckk.sh"
EOF
run C0 eager
T140="14.0 (the caches of TP <- TC and of TP alone compile)"
check "$T140" "$TMPD/p2child.ckk.sh:2
$TMPD/p2base.ckk.sh:1" "$OUT"
cat > "$TMPD/S14.sh" <<'EOF'
source "$TMPD/fam.sh"
source "$TMPD/p2base.sh"
lz_all TP
source "$TMPD/p2child.ckk.sh"; echo "ckk=$?"
lzst TP TC
TC.new c; echo "new=$?"; c.hi; echo "hi=$?"; c.own; echo "own=$?"
kk.isAbstract TC; echo "abs=$?"
EOF
pair "14.1 a cache's TC over a lazy parent TP: kk._ckk_built loads TP first, TC works as eagerly" S14 '' \
'L: TP=d TC='
cat > "$TMPD/S14b.sh" <<'EOF'
source "$TMPD/fam.sh"
source "$TMPD/p2base.sh"
lz_make TP
__kk_lz_TP=${__kk_lz_TP%"__kk_lz_end=TP"$'\n'}
source "$TMPD/p2child.ckk.sh" 2>"$TMPD/S14b.ckkerr"
echo "TC tables=${TC_class_methods[*]+left} registered=${_KKLASS_CLASS_SITE[TC]+yes}"
kk.isAbstract TC; echo "abs=$?"
defineClass TC2 TC 2>/dev/null; echo "sub=$?"
grep -c "kklass: class 'TC' of a compiled cache not built: its parent class 'TP' cannot be loaded" "$TMPD/S14b.ckkerr"
EOF
T142="14.2 the same with TP's text damaged: TC is not built (no method table, not registered, no subclass)"
run S14b lazy
check "$T142" $'TC tables= registered=\nabs=2\nsub=1\n1' "$OUT"
cat > "$TMPD/S14c.sh" <<'EOF'
source "$TMPD/fam.sh"
v=$'TP.new() { echo "old lazy TP.new"; }\n__kk_lz_end=TP\n'
if [[ $MODE == lazy ]]; then kk._lazy_reg TP "" v; fi
source "$TMPD/p2base.ckk.sh"; echo "ckk=$?"
defineClass TK TP method k 'echo k'; echo "def=$?"
TP.new p; p.hi
TK.new k; k.k
lzinfo "TP=[${_KKLASS_LAZY[TP]-}${_KKLASS_LAZY_DONE[TP]-}] text=${v+kept}"
EOF
pair "14.3 a cache that dumps TP (alone) over a lazy TP without a site: the dump replaces it (its old text is never evaluated later, by a subclass's hook either)" S14c '' \
'L: TP=[] text='

# ===========================================================================
# §15 a lazy class's file sourced again (Pascal, defineClass): the same-site
#     WARNING as eagerly, the class (static state too) as eagerly
# ===========================================================================
cat > "$TMPD/p3cls.sh" <<'EOF'
class TQ
    public
        var v
        constructor Create
        proc Show
        static var N
        static proc Inc
end
TQ.Create() { v=${1-}; }
TQ.Show() { echo "show $v N=${N-}"; }
TQ.Inc() { N=$(( ${N:-0} + 1 )); echo "inc $N"; }
build TQ
defineClass TR "" property a static_method sm 'echo sm' method m 'echo "m $a"'
EOF
cat > "$TMPD/S15.sh" <<'EOF'
source "$TMPD/fam.sh"
source "$TMPD/p3cls.sh"
TQ.Inc
lz_all TQ TR
source "$TMPD/p3cls.sh"; echo "resource=$?"
lzst TQ TR
TQ.Inc; TQ.new q 7; q.Show; TR.sm; TR.new r; r.a = 1; r.m
lz_state TQ TR | cksum
EOF
pair "15.1 source the file of the lazy TQ (Pascal, a static var + proc) and TR (defineClass) again: declareClass / kk._build_class_runtime load them first; output, warnings and state (cksum) as eagerly" S15 '' \
'L: TQ=d TR=d'

# ===========================================================================
# §16 damage after the tables: the method table is unset (not a class),
#     forget + rebuild clears the residue
# ===========================================================================
cat > "$TMPD/S16.sh" <<'EOF'
source "$TMPD/fam.sh"
TF_V=v1; source "$TMPD/cls_f.sh"
lz_make TF new constructor
__kk_lz_TF=${__kk_lz_TF/$'\n'TF.constructor ()/$'\n'if then fi$'\n'TF.constructor ()}
TF.new x 2>/dev/null; echo "new=$?"
lzst TF
echo "tables=${TF_class_methods[*]+left}"
kk.isAbstract TF; echo "abs=$?"
defineMethod TF z 'echo z' 2>/dev/null; echo "dm=$?"
kk.class --forget TF 2>&1; echo "forget=$?"
TF_V=v2; source "$TMPD/cls_f.sh"; echo "rebuild=$?"
TF.new f; f.a = 1; f.m
lzst TF
EOF
T161="16.1 a syntax error after the variables of the text: the method table is unset again (isAbstract rc 2, defineMethod refused); kk.class --forget of the failed class (silent: no load is tried) and a rebuild work"
run S16 lazy
check "$T161" $'new=1\nL: TF=f\ntables=\nabs=2\ndm=1\nforget=0\nrebuild=0\nm:1 v2\nL: TF=' "$OUT"

# ===========================================================================
# §17 a direct kk._lazy_need under set -e, an eager parent (rc 2 inside)
# ===========================================================================
cat > "$TMPD/S17.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TMid
set -e
kk._lazy_need TMid; echo "need=$?"
lzst TBase TMid
set +e
echo alive
EOF
T171="17.1 set -e, then kk._lazy_need of a lazy class with an eager parent: no exit (set +e inside the loader)"
run S17 lazy
check "$T171" $'need=0\nL: TBase= TMid=d\nalive' "$OUT"

# ===========================================================================
# §18 a stub that outlives the load (a text that defines its own stub again)
# ===========================================================================
cat > "$TMPD/S18.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_make TPt
t=$(declare -f TPt.new)
__kk_lz_TPt=${__kk_lz_TPt%"__kk_lz_end=TPt"$'\n'}$t$'\n'"__kk_lz_end=TPt"$'\n'
FUNCNEST=200
TPt.new p 2>&1; echo "rc=$?"
echo alive
EOF
T181="18.1 a text that defines its stub again: the stub's second call fails with a message (rc 1) instead of recursing (FUNCNEST=200)"
run S18 lazy
check "$T181" $'kklass: class TPt cannot be loaded: it is loaded already, yet one of its stubs was called (its text defines that stub again)\nrc=1\nalive' "$OUT"

# ===========================================================================
# §19 a caller's local of a table's name (dynamic scope): the load writes the
#     globals (`declare -g` forms), the caller's locals stay untouched
# ===========================================================================
cat > "$TMPD/S19.sh" <<'EOF'
source "$TMPD/fam.sh"
lz_all TBase TMid TLeaf
f() { local -A TBase_method_owner=() TBase_class_methods=(); TBase.new b q; echo "in f: ${#TBase_method_owner[@]} ${#TBase_class_methods[@]}"; }
f
echo "methods=${#TBase_class_methods[@]} owners=${#TBase_method_owner[@]}"
defineClass TK TBase method x 'echo x'; echo "def=$?"
TK.new k z; k.Hello h; echo "k hello=$?"; k.Draw; echo "k draw=$?"
lzst TBase
EOF
pair "19.1 the first use of TBase inside a function with locals TBase_method_owner / TBase_class_methods: the globals are TBase's (a subclass works), the locals stay empty" S19 \
'TBase.Create(q)
in f: 0 0
methods=3 owners=4
def=0
TBase.Hello name= args=h
k hello=3
TBase.Draw
k draw=0' \
'L: TBase=d'

# ===========================================================================
# §20 kk._lazy_classvar (L1 critic I2): every variable a class build makes
#     (defineClass with static / computed / lazy members, declareClass with
#     fields, properties, class vars, virtual / abstract / override, a
#     serializable class) is on kklass's one list of per-class tables
# ===========================================================================
cat > "$TMPD/S20.sh" <<'EOF'
source "$KKLASS_DIR/kklass.sh" || exit 9
source "$KKLASS_DIR/kklass_serializable.sh" || exit 9
mapfile -t pre < <(compgen -v)
declare -A before=()
for v in "${pre[@]}"; do before[$v]=1; done
defineClass CvA "" property name property area getArea lazy_property sum calcSum \
    static_property count static_method bump 'count=$((count + 1))' \
    method getArea 'echo 1' method calcSum 'echo 2'
defineClass CvB CvA method more 'echo more'
declareClass CvD ""
field FV
property V read FV write FV
classVar Total
constructor Create
virtual
procedure Run
abstract
procedure Todo
classFunction GetTotal
endClass
implementConstructor CvD 'FV=$1'
implement CvD.Run 'echo run'
implement CvD.GetTotal 'RESULT=$Total'
endImplementation CvD
declareClass CvE CvD
override
procedure Todo
endClass
implement CvE.Todo 'echo todo'
endImplementation CvE
defineSerializableClass CvS "" ":" string property a property b
bad="" n=0
mapfile -t post < <(compgen -v)
for v in "${post[@]}"; do
    [[ -z ${before[$v]-} ]] || continue
    for c in CvA CvB CvD CvE CvS; do
        if [[ $v == "${c}_"* ]]; then
            s=${v#"${c}_"}
            n=$((n + 1))
            [[ $s == parent_class ]] || kk._lazy_classvar "$s" || bad+=" $v"
        fi
    done
done
(( n > 40 )) && echo "many=yes" || echo "many=no ($n)"
echo "unlisted=[${bad# }]"
kk._lazy_classvar data; echo "data=$?"; kk._lazy_classvar class; echo "class=$?"; kk._lazy_classvar cache; echo "cache=$?"
EOF
kt_test_start "20.1 kk._lazy_classvar lists every per-class table a build makes (defineClass, declareClass, serializable); instance and unit names are not on it"
out=$(KKLASS_DIR="$KKLASS_DIR" TMPD="$TMPD" "$BASH" "$TMPD/S20.sh" 2>&1)
want='many=yes
unlisted=[]
data=1
class=1
cache=1'
if [[ $out == "$want" ]]; then kt_test_pass "20.1 kk._lazy_classvar covers the class tables"; else kt_test_fail "20.1 kk._lazy_classvar: got [$out]"; fi

kt_test_log "157_LazyClasses.sh completed"
