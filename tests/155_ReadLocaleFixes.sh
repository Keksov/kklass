#!/usr/bin/env bash
# ReadLocaleFixes (the kbool core read audit, R2-K; docs/dev/read-audit-core)
# — kklass's reads of user text no longer trip bash 5.1/5.2's UTF-8 `read`
# bug: a lone UTF-8 lead byte (a Latin-1 `é`, 0xE9) and the LF after it are
# taken as one character, so a line read runs on into the next line, or, on
# the LAST line (every here-string ends in an LF), to EOF with rc 1 and the LF
# kept in the value when IFS holds no LF. ktest.sh pins LC_ALL=C.UTF-8, so on
# bash 5.1/5.2 every row below fails on the kklass before the fix; bash 5.3
# has no such bug (the rows pin the same results there).
#   K1 kkp.compile / kkp._prescan_unit: the .kkp file is a mapfile — a
#      Latin-1 comment no longer swallows the next statement or `unit X;`;
#   K2 loadObjects: a mapfile — a record ending in 0xE9 no longer swallows
#      the next record;
#   K3 the generated fromString strips one trailing LF from every field and
#      ignores the read's rc 1 (set -e cannot abort it) — both read forms
#      (here-string; printf for 16384+ characters) and a multibyte separator;
#   K4 the path splits (kk.compiler._fold, kk.compiler._relpath,
#      kk._class_site_text) are word splits under set -f: the same fields as
#      `IFS=/ read -r -a` (the case table), no glob, the caller's IFS and
#      set -f state kept, and no LF after a last part ending in 0xE9; a real
#      compile of a source file named c<E9> writes its site with no LF;
#   K5 the compiler's function-name loops are mapfiles: a function name
#      ending in 0xE9 no longer hides the next name (the class's .new).
# And the documented behaviour changes of the mapfile reads: a NUL byte ends
# its line (.kkp, loadObjects); an unreadable FILE is rc 1, RESULT=''
# (SKIP where chmod 000 still leaves it readable: root, Git-bash on NTFS);
# the from* methods get the caller's stdin, no longer FILE.
# The compiler's functions are tested from a sed extract of kklass_compiler.sh
# (the tool exits when sourced without arguments).

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "ReadLocaleFixes" "$(dirname "$0")" "$@"

KKLASS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$KKLASS_DIR/kklass.sh"
source "$KKLASS_DIR/kklass_serializable.sh"
source "$KKLASS_DIR/kklass_kkp.sh"

TMPD="$(cd "$(kt_fixture_tmpdir)" && pwd)"
E9=$'\xe9'

# Exact reader: the instance store, no $( ) trimming. V = the value.
val() { local -n __t_d="${1}_data"; V="${__t_d[$2]-}"; }

# ---------------------------------------------------------------------------
# K1 kkp
{
    printf 'interface\n\ntype\n  TRlCnt = class\n  private\n    FValue: Integer;\n  public\n'
    printf '    property Value read FValue write FValue;\n    procedure Increment;\n    function GetValue;\n  end;\n\n'
    printf 'implementation\n\nprocedure TRlCnt.Increment;\nbegin\n'
    printf '// add one, caf\xe9\n'
    printf 'FValue=$((FValue + 1))\nend;\n\n'
    printf 'function TRlCnt.GetValue;\nbegin\nRESULT="$FValue"\nend;\n\nend.\n'
} > "$TMPD/cnt.kkp"

kt_test_start "K1 kkp: a body comment ending in a Latin-1 byte does not swallow the next statement"
kkp.compile "$TMPD/cnt.kkp" "$TMPD/cnt.sh" >/dev/null 2>&1; rc=$?
r=''
if (( rc == 0 )) && source "$TMPD/cnt.sh" >/dev/null 2>&1; then
    TRlCnt.new rlc; rlc.Value = 1; rlc.Increment; rlc.GetValue >/dev/null; r=$RESULT
fi
n=$(grep -c 'FValue\\ +\\ 1' "$TMPD/cnt.sh" 2>/dev/null)
if [[ $rc == 0 && $r == 2 && $n == 1 ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc GetValue=[$r] (want 2) translated increment lines=$n (want 1)"; fi

printf '// a unit, caf\xe9\nunit rlu;\n\ninterface\n\ntype\n  TRlU = class\n  public\n    procedure Hi;\n  end;\n\nimplementation\n\nprocedure TRlU.Hi;\nbegin\necho hi\nend;\n\nend.\n' > "$TMPD/rlu.kkp"

kt_test_start "K1 kkp: a comment ending in a Latin-1 byte before 'unit X;' -> the unit header is written"
kkp.compile "$TMPD/rlu.kkp" "$TMPD/rlu.sh" >/dev/null 2>"$TMPD/rlu.err"; rc=$?
L=()
[[ -f $TMPD/rlu.sh ]] && mapfile -t L < "$TMPD/rlu.sh"
if [[ $rc == 0 && ${L[2]-} == 'kk.unit rlu || return $__kk_unit_rc' && ! -s $TMPD/rlu.err ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc line 3=[${L[2]-}] err=[$(head -c 300 "$TMPD/rlu.err")]"; fi

# the file ends in `end;` without an LF (and without `end.`), after a comment
# ending in 0xE9: a read loop merged the two, the method was unterminated
printf 'interface\n\ntype\n  TRlT = class\n  public\n    function Get;\n  end;\n\nimplementation\n\nfunction TRlT.Get;\nbegin\nRESULT=tail\n// done, caf\xe9\nend;' > "$TMPD/rlt.kkp"

kt_test_start "K1 kkp: a last line without an LF after a Latin-1 comment is still read"
kkp.compile "$TMPD/rlt.kkp" "$TMPD/rlt.sh" >/dev/null 2>&1; rc=$?
r=''
if (( rc == 0 )) && source "$TMPD/rlt.sh" >/dev/null 2>&1; then TRlT.new rlt; rlt.Get >/dev/null; r=$RESULT; fi
if [[ $rc == 0 && $r == tail ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$rc Get=[$r]"; fi

printf 'interface\n\ntype\n  TRlZ = class\n  public\n    function Get;\n  end;\n\nimplementation\n\nfunction TRlZ.Get;\nbegin\nRESULT=ok\0X\nend;\n\nend.\n' > "$TMPD/rlz.kkp"

kt_test_start "K1 kkp: a NUL byte ends its line (RESULT=ok<NUL>X -> RESULT=ok)"
kkp.compile "$TMPD/rlz.kkp" "$TMPD/rlz.sh" >/dev/null 2>&1; rc=$?
r=''
if (( rc == 0 )) && source "$TMPD/rlz.sh" >/dev/null 2>&1; then TRlZ.new rlz; rlz.Get >/dev/null; r=$RESULT; fi
if [[ $rc == 0 && $r == ok ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$rc Get=[$r] (want ok; a read loop gave okX)"; fi

# ---------------------------------------------------------------------------
# K2 loadObjects, K3 fromString
defineSerializableClass TRlRec "" ":" string property id property name

kt_test_start "K2 loadObjects: a record ending in a Latin-1 byte + 2 records -> 3 objects, bytes equal"
printf 'TRlRec:1:Jos\xe9\nTRlRec:2:Ann\nTRlRec:3:Bob\n' > "$TMPD/objs.txt"
declare -a OL=()
loadObjects "$TMPD/objs.txt" TRlRec OL >/dev/null 2>&1; rc=$?
got=''
for o in "${OL[@]}"; do val "$o" id; got+="$V="; val "$o" name; got+="$V;"; done
want="1=Jos$E9;2=Ann;3=Bob;"
if [[ $rc == 0 && ${#OL[@]} == 3 && $got == "$want" ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc objects=${#OL[@]} got=$(printf '%q' "$got")"; fi

kt_test_start "K2 loadObjects: a NUL byte ends its line (TRlRec:5:ab<NUL>cd -> name ab)"
printf 'TRlRec:5:ab\0cd\n' > "$TMPD/nul.txt"
declare -a OL=()
loadObjects "$TMPD/nul.txt" TRlRec OL >/dev/null 2>&1; rc=$?
nm=''; (( ${#OL[@]} == 1 )) && { val "${OL[0]}" name; nm=$V; }
if [[ $rc == 0 && ${#OL[@]} == 1 && $nm == ab ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc objects=${#OL[@]} name=$(printf '%q' "$nm") (want ab; a read loop gave abcd)"; fi

kt_test_start "K2 loadObjects: an unreadable FILE -> rc 1, RESULT='', nothing loaded"
printf 'TRlRec:6:x\n' > "$TMPD/noread.txt"
chmod 000 "$TMPD/noread.txt" 2>/dev/null
if (( EUID == 0 )) || [[ -r $TMPD/noread.txt ]]; then
    kt_test_pass "SKIP: ENV: chmod 000 leaves the file readable here (root, or a file system without POSIX modes)"
else
    declare -a OL=()
    RESULT=before; loadObjects "$TMPD/noread.txt" TRlRec OL > "$TMPD/nr.out" 2> "$TMPD/nr.err"; rc=$?
    if [[ $rc == 1 && -z $RESULT && ${#OL[@]} == 0 && ! -s $TMPD/nr.out && ! -s $TMPD/nr.err ]]; then kt_test_pass "ok"
    else kt_test_fail "rc=$rc RESULT=[$RESULT] objects=${#OL[@]} out=[$(<"$TMPD/nr.out")] err=[$(head -c 200 "$TMPD/nr.err")] (a read loop gave rc 0, RESULT=0)"; fi
fi
chmod 644 "$TMPD/noread.txt" 2>/dev/null

kt_test_start "K2 loadObjects: the from* methods get the caller's stdin, not FILE"
defineSerializableClass TRlIn "" ":" string property id
# a fromString that reads one line of its stdin and logs it
defineMethod TRlIn fromString 'IFS= read -r __rl_s || __rl_s=EOF; printf "%s\n" "$__rl_s" >> "$RL_LOG"; kk._return "$this"' >/dev/null 2>&1
RL_LOG="$TMPD/stdin.log"; : > "$RL_LOG"
printf 'TRlIn:1\nTRlIn:2\n' > "$TMPD/in.txt"
printf 'CALLER\n' > "$TMPD/caller.txt"
declare -a OL=()
loadObjects "$TMPD/in.txt" TRlIn OL < "$TMPD/caller.txt" >/dev/null 2>&1; rc=$?
mapfile -t L < "$RL_LOG"
if [[ $rc == 0 && ${#OL[@]} == 2 && ${L[*]-} == 'CALLER EOF' ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc objects=${#OL[@]} (want 2) stdin lines seen=[${L[*]-}] (want CALLER EOF; a read loop gave TRlIn:2 and 1 object)"; fi

kt_test_start "K3 fromString: TRlRec:9:Jos<E9> -> name Jos<E9>, no LF, rc 0"
TRlRec.new rr1
rr1.fromString "TRlRec:9:Jos$E9" >/dev/null; rc=$?
val rr1 id; i=$V; val rr1 name; nm=$V
if [[ $rc == 0 && $i == 9 && $nm == "Jos$E9" ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc id=$(printf '%q' "$i") name=$(printf '%q' "$nm")"; fi

kt_test_start "K3 fromString: a record of 16384+ characters (the printf read) ending in <E9> -> exact"
printf -v big '%*s' 16400 ''; big=${big// /a}$E9
TRlRec.new rr2
rr2.fromString "TRlRec:7:$big" >/dev/null; rc=$?
val rr2 id; i=$V; val rr2 name; nm=$V
if [[ $rc == 0 && $i == 7 && $nm == "$big" ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc id=$(printf '%q' "$i") name length ${#nm} (want ${#big}), last bytes $(printf '%q' "${nm: -3}")"; fi

kt_test_start "K3 fromString: a multibyte separator still splits, the last field ends in <E9>"
defineSerializableClass TRlSec "" "§" string property id property name
TRlSec.new rs1
rs1.fromString "TRlSec§4§Jos$E9" >/dev/null; rc=$?
val rs1 id; i=$V; val rs1 name; nm=$V
rs1.toString > "$TMPD/sec.txt"; mapfile -t L < "$TMPD/sec.txt"
if [[ $rc == 0 && $i == 4 && $nm == "Jos$E9" && ${L[0]-} == "TRlSec§4§Jos$E9" ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc id=$(printf '%q' "$i") name=$(printf '%q' "$nm") toString=$(printf '%q' "${L[0]-}")"; fi

kt_test_start "K3 fromString under set -e: the read's rc 1 (bash 5.1/5.2) does not abort the caller"
TRlRec.new rr3
( set -e; rr3.fromString "TRlRec:8:Jos$E9" >/dev/null; printf 'alive\n' ) > "$TMPD/sete.txt" 2>&1; rc=$?
if [[ $rc == 0 && $(<"$TMPD/sete.txt") == alive ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc out=[$(head -c 200 "$TMPD/sete.txt")]"; fi

# ---------------------------------------------------------------------------
# K4 path splits
CF="$TMPD/cfuncs.sh"
sed -n '/^kk\.compiler\._collect_classes() {/,/^}/p; /^kk\.compiler\._fold() {/,/^}/p; /^kk\.compiler\._relpath() {/,/^}/p' \
    "$KKLASS_DIR/kklass_compiler.sh" > "$CF"
source "$CF"
mkdir -p "$TMPD/g"; : > "$TMPD/g/a"; : > "$TMPD/g/b"
# a backslash path, written without a backslash in this file's text
BS=$(printf '\x5c')

kt_test_start "K4 kk.compiler._fold: the case table (same fields as read -a, no glob, LF-free after <E9>), caller state kept"
if ! declare -F kk.compiler._fold kk.compiler._relpath kk.compiler._collect_classes >/dev/null; then
    kt_test_fail "the sed extract of kklass_compiler.sh lacks a function: $(grep -c '() {' "$CF") found"
else
    bad=''
    declare -a FT=(
        '/a//b/' '/a/b'
        '/a/./b/../c' '/a/c'
        "C:${BS}x${BS}y" 'C:/x/y'
        '/home/u/my dir/f x.sh' '/home/u/my dir/f x.sh'
        '/x/*/y' '/x/*/y'
        '/*' '/*'
        '/' '/'
        '' '/'
        '//a' '/a'
        "/home/u/caf$E9" "/home/u/caf$E9"
        "/home/caf$E9/x" "/home/caf$E9/x"
    )
    cd "$TMPD/g" || exit 1
    for (( k = 0; k < ${#FT[@]}; k += 2 )); do
        REPLY=''; kk.compiler._fold "${FT[k]}"
        [[ $REPLY == "${FT[k+1]}" ]] || bad+=" [$(printf '%q' "${FT[k]}") -> $(printf '%q' "$REPLY"), want $(printf '%q' "${FT[k+1]}")]"
    done
    [[ $- != *f* ]] || bad+=" [set -f leaked]"
    [[ $IFS == $' \t\n' ]] || bad+=" [IFS changed: $(printf '%q' "$IFS")]"
    set -f; kk.compiler._fold /a/b; [[ $- == *f* ]] || bad+=" [a caller's set -f was turned off]"; set +f
    cd "$KKLASS_DIR" || exit 1
    if [[ -z $bad ]]; then kt_test_pass "$(( ${#FT[@]} / 2 )) cases ok"; else kt_test_fail "${bad# }"; fi
fi

kt_test_start "K4 kk.compiler._relpath: the case table, a last part ending in <E9>"
bad=''
declare -a RT=(
    '/a/b/c' '/a/b/x/y.sh' '../x/y.sh'
    '/a/b' '/a/b/f.sh' 'f.sh'
    '/a' '/b/f.sh' '/b/f.sh'
    '/a/my dir' '/a/my dir/f x.sh' 'f x.sh'
    '/a/*' '/a/*/f' 'f'
    "/h/caf$E9" "/h/caf$E9/f.sh" 'f.sh'
    '/h' "/h/caf$E9" "caf$E9"
)
cd "$TMPD/g" || exit 1
for (( k = 0; k < ${#RT[@]}; k += 3 )); do
    REPLY=''; kk.compiler._relpath "${RT[k]}" "${RT[k+1]}"
    [[ $REPLY == "${RT[k+2]}" ]] || bad+=" [$(printf '%q' "${RT[k]}") $(printf '%q' "${RT[k+1]}") -> $(printf '%q' "$REPLY"), want $(printf '%q' "${RT[k+2]}")]"
done
[[ $- != *f* ]] || bad+=" [set -f leaked]"
[[ $IFS == $' \t\n' ]] || bad+=" [IFS changed]"
cd "$KKLASS_DIR" || exit 1
if [[ -z $bad ]]; then kt_test_pass "$(( ${#RT[@]} / 3 )) cases ok"; else kt_test_fail "${bad# }"; fi

kt_test_start "K4 kk._class_site_text: a message path ending in <E9> has no LF; folding and globs as before"
bad=''
declare -a ST=(
    $'\x1d'"/home/u/./caf$E9:12" "/home/u/caf$E9:12"
    $'\x1d/a//b/../c.sh:3\x1f/x/*/y.sh:4' '/a/c.sh:3 <- /x/*/y.sh:4'
    $'\x1d:0' '(no file):0'
    $'r\x1d'"C:${BS}p${BS}q.sh:7" 'C:/p/q.sh:7'
)
cd "$TMPD/g" || exit 1
for (( k = 0; k < ${#ST[@]}; k += 2 )); do
    __kk_site_txt=''; kk._class_site_text "${ST[k]}"
    [[ $__kk_site_txt == "${ST[k+1]}" ]] || bad+=" [$(printf '%q' "${ST[k]}") -> $(printf '%q' "$__kk_site_txt"), want $(printf '%q' "${ST[k+1]}")]"
done
[[ $- != *f* ]] || bad+=" [set -f leaked]"
[[ $IFS == $' \t\n' ]] || bad+=" [IFS changed]"
cd "$KKLASS_DIR" || exit 1
if [[ -z $bad ]]; then kt_test_pass "$(( ${#ST[@]} / 2 )) cases ok"; else kt_test_fail "${bad# }"; fi

kt_test_start "K4 a compile of a source file named c<E9>: the cache's site reference has no LF"
mkdir -p "$TMPD/src" "$TMPD/out"
SRC="$TMPD/src/c$E9"
if ! printf 'defineClass TRlSite "" method hi %s\n' "'echo hi'" > "$SRC" 2>/dev/null || [[ ! -f $SRC ]]; then
    kt_test_pass "SKIP: ENV: the file system refuses the file name c<E9>"
else
    ( cd "$TMPD" && "$BASH" "$KKLASS_DIR/kklass_compiler.sh" "$SRC" "$TMPD/out/c.ckk.sh" >/dev/null 2>"$TMPD/cerr.txt" ); rc=$?
    L=(); [[ -f $TMPD/out/c.ckk.sh ]] && mapfile -t L < "$TMPD/out/c.ckk.sh"
    b=''
    for l in "${L[@]}"; do [[ $l == 'kk._ckk_begin '* ]] && { b=$l; break; }; done
    printf -v want1 '%q' "../src/c$E9"
    printf -v want2 '%q' "$SRC"
    if [[ $rc == 0 && $b == "kk._ckk_begin '' $want1 $want2" ]]; then kt_test_pass "ok"
    else kt_test_fail "rc=$rc begin line=[$b] want=[kk._ckk_begin '' $want1 $want2] err=[$(head -c 300 "$TMPD/cerr.txt")]"; fi
fi

# ---------------------------------------------------------------------------
# K5 compgen loops. compgen prints the names sorted; the name TRlK.nev<E9>
# differs from TRlK.new first at v < w, so in any collation it sorts right
# before TRlK.new (only a name starting TRlK.nev could come between, and
# there is none): a read loop merged the two and lost TRlK.new.
kt_test_start "K5 kk.compiler._collect_classes: a function name ending in <E9> does not hide the next class"
defineClass TRlK "" method hi 'echo hi' >/dev/null 2>&1
eval "$(printf 'TRlK.nev\xe9() { echo c; }')"
CL=()
kk.compiler._collect_classes CL
got=" ${CL[*]} "
mapfile -t FN < <(compgen -A function TRlK.)
prev=''; for (( k = 1; k < ${#FN[@]}; k++ )); do [[ ${FN[k]} == TRlK.new ]] && prev=${FN[k-1]}; done
if [[ $got == *' TRlK '* ]]; then kt_test_pass "ok (the name before TRlK.new: $(printf '%q' "$prev"))"
else kt_test_fail "TRlK not collected: $(printf '%q' "$got")"; fi
unset -f "TRlK.nev$E9"

kt_test_start "K5 compile_class_file: a class function ending in <E9> does not hide the next (.new is in the cache)"
cat > "$TMPD/k5.kk" <<'EOF'
defineClass TRlK2 "" method hi 'echo hi'
eval "$(printf 'TRlK2.nev\xe9() { echo c; }')"
EOF
( cd "$TMPD" && "$BASH" "$KKLASS_DIR/kklass_compiler.sh" k5.kk k5.ckk.sh >/dev/null 2>"$TMPD/k5err.txt" ); rc=$?
out=$(cd "$TMPD" && "$BASH" -c 'source ./k5.ckk.sh || exit 3; TRlK2.new o; o.hi; "TRlK2.nev$1"' _ "$E9" 2>&1)
if [[ $rc == 0 && $out == $'hi\nc' ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc run=[$out] err=[$(head -c 300 "$TMPD/k5err.txt")]"; fi

kt_test_log "155_ReadLocaleFixes.sh completed"
