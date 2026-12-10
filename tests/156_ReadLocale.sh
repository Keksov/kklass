#!/usr/bin/env bash
# ReadLocale — static check of kklass's own files for `read` calls that bash's
# UTF-8 `read` bugs can hit (the kbool core read audit,
# docs/dev/read-audit-core/PLAN.md R3; a port of kcl/tests/016_ReadLocale.sh,
# kcl README §1.6; kklass CONTRIBUTING.md "Reading text"):
#   bug 1  bash 5.1 / 5.2: a lone UTF-8 lead byte and the delimiter after it
#          are taken as one character, so the line runs on into the next
#          (a `read` whose delimiter is LF or another printable byte). The
#          LAST line is hit too: with no next line the read runs to EOF,
#          returns 1, and keeps the LF in the value when IFS holds no LF —
#          every here-string ends in that LF (`<<<` adds it), and so does
#          `< <(printf '%s\n' ...)`;
#   bug 2  every bash: a timed read that times out inside a multibyte
#          character loses the bytes after its first.
#
# A `read` passes the main check when one of these holds:
#   P  an `LC_ALL=C` prefix on the read itself;
#   L  its function sets `local ... LC_ALL=C` on an earlier line (also
#      behind the readonly guard `if [[ ${LC_ALL[@]@a} != *r* ]];
#      then local LC_ALL=C; fi`, and in an L-2 guard's
#      `elif [[ ... ]]; then local LC_ALL=C`);
#   N  it is untimed (no `-t`, also inside combined flags like `-rt`, no
#      array-expanded options) and reads with `-d ''` or `-N` (neither is
#      hit by bug 1);
#   Z  a `read -t 0` probe (it reads nothing);
#   R  it is the first line of an `if [[ ${LC_ALL[@]@a} == *r* ]]; then`
#      branch (only a readonly LC_ALL takes it, and the C locale cannot be
#      had there; the other branch is checked as any read);
#   A  its function is on the ALLOW list below, with the reason.
# And the last-line rule (E): a read fed by a here-string or by
# `< <(printf ...)` on the same line is flagged unless P, L or N holds or its
# function is on the EALLOW list with the reason why its LAST field cannot
# end in a lone lead byte (or why the effect is harmless), when
#   * its IFS holds no LF — an `IFS=X` prefix without `\n` in X, or no
#     prefix in a function that assigned IFS on an earlier line (the LF is
#     kept in the value), or
#   * its rc is used — `if` / `while` / `until` / `elif` / `||` / `&&` on the
#     line (the read returns 1 at that last line, whatever IFS).
# A default-IFS read whose rc is not used passes E: a kept LF is trailing IFS
# whitespace and is trimmed.
# mapfile / readarray are never hit and are not checked; prefer them for
# whole-file and command-output line loops.
#
# Scanned: kklass's *.sh outside tests/, docs/, examples/, bench/ (the
# generated fromString read in kklass_serializable.sh is a code line too).
# Comment lines and kklass `property X read Y` lines are skipped; the text of
# a double-quoted string is blanked first (a message saying "(read it ...)"
# is prose) unless it holds `$(` or a `read -OPTION` (generated code such as
# `eval "IFS=: read -r ..."` is checked); single-quoted strings and escaped
# characters are skipped while looking for the quotes. A `}` at the start of
# a line ends the function: reads after it are top-level (function ''). An
# ALLOW / EALLOW entry that no longer matches a flagged read fails too, so the
# lists stay honest. The patterns and the scanner are checked against sample
# lines and sample functions.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KTESTS_LIB_DIR="$SCRIPT_DIR/../../ktests"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "ReadLocale" "$SCRIPT_DIR" "$@"

ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# "FILE FUNCTION" -> the reason the reads there are safe without the C locale
# (the core read audit's R1 table, docs/dev/read-audit-core/R1_TABLE.md)
SITE_US="IFS=<US> split of class-site positions from a here-string: one line, every field ends in its :LINE digits, never a lone lead byte (IFS splits are not hit)"
declare -A ALLOW=(
    ['kklass.sh kk._name_in_use']="$SITE_US"
    ['kklass.sh kk._taken_check']="$SITE_US"
    ['kklass.sh kk._class_site_same']="$SITE_US"
    ['kklass.sh kk._class_site_text']="$SITE_US (the path splits are word splits, K4)"
    ['kklass.sh kk._ckk_file_format']="at most 40 header lines of a compiled cache, the compiler's own: '# Source: PATH' is followed by an empty line (a merge eats only that), 'kk._ckk_begin %q %q %q' ends ASCII (%q writes a lone lead byte as \$'\\351')"
    ['kklass.sh kk._fn_text_open']="umask output (octal digits)"
    ['kklass_compiler.sh kk.compiler._site_part']="$SITE_US"
    ['kklass_compiler.sh kk.compiler._sweep']="find's paths of folders in TMPDIR named kklass_compiler.* (any suffix, so a name can end in a lone lead byte): a merge only lengthens one entry, \${p##*/} keeps the later name, and a missed mark only skips the delete of an aged folder"
    ['kklass_compiler.sh compile_class_file']="compgen -A variable names ([A-Za-z0-9_]); the function-name loop is a mapfile (K5)"
    ['kklass_kkp.sh kkp._normalize_decl']="default-IFS word split of one declaration whose CRs and LFs are already blanks: a kept LF would be trimmed as IFS whitespace"
    ['kklass_kkp.sh kkp._emit_class_var_decl']="IFS=, split of field names (identifiers): a kept LF only follows a non-identifier byte, which kklass refuses anyway"
    ['kklass_kkp.sh kkp._emit_property_decl']="default-IFS splits of a property declaration: a kept LF is trimmed as IFS whitespace"
    ['kklass_kkp.sh kkp._emit_field_decl']="as kkp._emit_class_var_decl"
    ['kklass_kkp.sh kkp._emit_method_decl']="IFS=; split of a signature and its directives: the last part ends in an ASCII keyword, ')' or an identifier"
    ['kklass_kkp.sh kkp._begin_method_impl']="as kkp._emit_method_decl"
    ['kklass_kkp.sh kkp.compile']="IFS=, split of a uses list: every name is regex-checked after the split, a kept LF only follows a byte the check refuses (the file itself is a mapfile, K1)"
    ['kklass_serializable.sh _addSerializable_string']="the generated fromString read of a user record (K3): it runs in the caller's locale by design (an LC_ALL=C prefix would break a multibyte separator, decision D3); the next generated line strips the one LF the last-line bug can leave in a field, and rc 1 is ignored (|| :)"
)

# rule E: "FILE FUNCTION" -> why the LAST field of its here-string / printf
# reads cannot end in a lone UTF-8 lead byte, or why a kept LF is harmless
declare -A EALLOW=(
    ['kklass.sh kk._name_in_use']="the last position ends in :LINE digits"
    ['kklass.sh kk._taken_check']="the last position ends in :LINE digits"
    ['kklass.sh kk._class_site_same']="the last position ends in :LINE digits"
    ['kklass.sh kk._class_site_text']="the last position ends in :LINE digits"
    ['kklass_compiler.sh kk.compiler._site_part']="the last position ends in :LINE digits"
    ['kklass_kkp.sh kkp._emit_class_var_decl']="the last field name is checked as an identifier by kklass: a byte before a kept LF is refused anyway"
    ['kklass_kkp.sh kkp._emit_field_decl']="as kkp._emit_class_var_decl"
    ['kklass_kkp.sh kkp._emit_method_decl']="the last part is a directive or a signature (an ASCII keyword, ')' or an identifier)"
    ['kklass_kkp.sh kkp._begin_method_impl']="as kkp._emit_method_decl"
    ['kklass_kkp.sh kkp.compile']="the last uses name goes through kkp._trim (which removes a kept LF) and then the name check [A-Za-z_][A-Za-z0-9_]*, which the lone lead byte fails: an error, never a silent pass"
    ['kklass_serializable.sh _addSerializable_string']="the generated line after the read strips one trailing LF from every field (K3)"
)

q="'"
# a NAME=VALUE prefix's VALUE: unquoted text, '...', "..." ($'..' = $ + '..')
VAL="([^[:space:]${q}\"]|${q}[^${q}]*${q}|\"[^\"]*\")*"
# the start of a `read` command: line start or a command separator / keyword,
# and an optional keyword (then, do, else, ...), then optional NAME=VALUE
# prefixes (IFS=, LC_ALL=C); group 4 = the prefixes
RD_PAT="(^|[;&|({!)\"])[[:space:]]*((then|do|else|elif|if|while|until)[[:space:]]+)?((([A-Z_]+=${VAL})[[:space:]]+)*)((builtin|command)[[:space:]]+)?read[[:space:]]"
# an IFS assignment: group 2 = its value
IFS_PAT="(^|[[:space:];(])IFS=(${VAL})([[:space:];]|$)"
# a read fed by a here-string or by printf through a process substitution
FEED_PAT="<<<|<[[:space:]]*<\([[:space:]]*(command[[:space:]]+)?printf[[:space:]]"
# the tokens blank() steps over: an escaped character, a single-quoted
# string, a double-quoted string (escapes honoured); the leftmost one wins
TOK_PAT='\\.|'"${q}[^${q}]*${q}"'|"([^"\\]|\\.)*"'
# a line whose read's rc is used (rule E)
RC_PAT='(^|[;&|({!)[:space:]])(if|while|until|elif)[[:space:]]|[|][|]|&&'

# rd_kind LINE — R: "C" (prefix), "Z" (probe), "N" (untimed -d ''/-N), "" (none)
rd_kind() {
    local l=$1
    R=''
    if [[ $l =~ (^|[[:space:]])LC_ALL=C[[:space:]]+([A-Z_]+=[^[:space:]]*[[:space:]]+)*((builtin|command)[[:space:]]+)?read[[:space:]] ]]; then R=C; return; fi
    if [[ $l =~ read[[:space:]]+(-[a-z]+[[:space:]]+)*-t[[:space:]]+0([[:space:]]|$) ]] && [[ ! $l =~ -t[[:space:]]+[^0[:space:]] ]]; then R=Z; return; fi
    if [[ ! $l =~ [[:space:]]-[a-zA-Z]*t && $l != *'[@]}"'* && $l != *':+-t'* ]]; then
        if [[ $l == *"-d ''"* || $l =~ [[:space:]]-N[[:space:]] ]]; then R=N; fi
    fi
}

# blank LINE — B: LINE with the text of every double-quoted string that holds
# neither `$(` nor a `read -OPTION` replaced by "" (prose in messages is not
# code); escaped characters and single-quoted strings are stepped over, so a
# quote inside them pairs with nothing
blank() {
    local l=$1 out='' m
    while [[ $l =~ $TOK_PAT ]]; do
        m=${BASH_REMATCH[0]}
        out+=${l%%"$m"*}
        if [[ $m != '"'* || $m == *'$('* || $m =~ (^|[^[:alnum:]_])read[[:space:]]+-[a-zA-Z] ]]; then
            out+=$m
        else
            out+='""'
        fi
        l=${l#*"$m"}
    done
    B=$out$l
}

# a line that pins the C locale for the rest of its function (rule L)
PIN_RE='(^|[[:space:]])local[[:space:]]([^#]*[[:space:]])?LC_ALL=C([[:space:];]|$)'
# the head of a readonly-only branch (rule R)
RO_IF='^[[:space:]]*if[[:space:]]+\[\[[[:space:]]+\$\{LC_ALL\[@\]@a\}[[:space:]]+==[[:space:]]+\*r\*[[:space:]]+\]\];[[:space:]]+then[[:space:]]*$'

# scan_lines REL — scans the array L (the lines of REL). FLAG / EFLAG:
# "REL fn" -> the first flagged line (main check / rule E); NSITE, NESITE
# count the read sites and the here-string / printf-fed ones.
declare -A FLAG=() EFLAG=()
NSITE=0 NESITE=0
scan_lines() {
    local rel=$1 line n=0 fn='' pinned=0 rog=-9 fifs=0 blk v lacks
    for line in "${L[@]}"; do
        n=$(( n + 1 ))
        if [[ $line =~ ^([A-Za-z_][A-Za-z0-9_.:-]*)\(\)[[:space:]]*\{ ]]; then
            fn=${BASH_REMATCH[1]} pinned=0 fifs=0
        elif [[ $line == '}'* ]]; then
            fn='' pinned=0 fifs=0     # the function ended: what follows is top level
            continue
        fi
        [[ $line =~ ^[[:space:]]*# ]] && continue
        [[ $line =~ ^[[:space:]]*property[[:space:]] ]] && continue
        blank "$line"; line=$B
        [[ $line =~ $PIN_RE ]] && pinned=1
        [[ $line =~ $RO_IF ]] && rog=$n
        if ! [[ $line =~ $RD_PAT ]]; then
            # an IFS assignment that is not a read's prefix sets the function's IFS
            if [[ $line =~ $IFS_PAT ]]; then
                if [[ ${BASH_REMATCH[2]} == *'\n'* ]]; then fifs=0; else fifs=1; fi
            fi
            continue
        fi
        blk=${BASH_REMATCH[4]}
        NSITE=$(( NSITE + 1 ))
        rd_kind "$line"
        if [[ $line =~ $FEED_PAT ]]; then
            NESITE=$(( NESITE + 1 ))
            if [[ $R != C && $R != N ]] && (( ! pinned )); then
                lacks=$fifs
                if [[ " $blk" =~ $IFS_PAT ]]; then
                    v=${BASH_REMATCH[2]}
                    if [[ $v == *'\n'* ]]; then lacks=0; else lacks=1; fi
                fi
                [[ $line =~ $RC_PAT ]] && lacks=1
                if (( lacks )); then
                    [[ -n ${EFLAG["$rel $fn"]+x} ]] || EFLAG["$rel $fn"]="$rel:$n: ${line#"${line%%[![:space:]]*}"}"
                fi
            fi
        fi
        [[ -n $R ]] && continue
        (( pinned )) && continue
        (( rog == n - 1 )) && continue
        [[ -n ${FLAG["$rel $fn"]+x} ]] || FLAG["$rel $fn"]="$rel:$n: ${line#"${line%%[![:space:]]*}"}"
    done
}

scan() {
    local f
    while IFS= read -r -d '' f; do
        L=()
        mapfile -t L < "$f"
        scan_lines "${f#"$ROOT"/}"
    done < <(find "$ROOT" \( -path "$ROOT/tests" -o -path "$ROOT/docs" -o -path "$ROOT/examples" \
                 -o -path "$ROOT/bench" -o -path "$ROOT/.git" \) -prune -o -name '*.sh' -type f -print0 | LC_ALL=C sort -z)
}

kt_test_start "the read pattern matches its samples and skips prose"
bad=''
for s in 'IFS= read -r x' '    while IFS= read -r -d "$d" -u 3 l || :; do' 'if ! IFS= read -r -N 1 c; then' \
         '{ read -r a < f; } 2>/dev/null' 'x=1; read -r y' 'LC_ALL=C IFS= read -r -u 0 l' \
         "    IFS=' ' read -r t r < f" "IFS=\$'\\x1f' read -r -a A <<<\"\$s\"" \
         "then IFS='\${separator}' read -r\${prop_read} <<< x" "else IFS=: read -r a b < <(printf x)" '    while (( n++ < 40 )) && IFS= read -r l; do' \
         'case $k in a) IFS= read -r ans ;; esac' 'builtin read -r l < f' '    command read -r l < f' \
         'eval "IFS=: read -r $vars <<< \$1"' "printf '%s\"' x; IFS= read -r l < f; echo \"y\""; do
    blank "$s"
    [[ $B =~ $RD_PAT ]] || bad+=" [must match: $s]"
done
for s in '        property count read GetCount' 'kk.debug "gawk would read stdin"' 'mapfile -t a < f' 'x_read -r' \
         '        echo "Error: a body binds no fields (read it with \$this.F, or \"x\")" >&2' \
         "kk.debug \"the file can't be read\"; x=1"; do
    blank "$s"
    if [[ $B =~ $RD_PAT && $s != *'property'* ]]; then bad+=" [must not match: $s]"; fi
done
rd_kind 'LC_ALL=C IFS= read -r -t 1 -u 0 l'; [[ $R == C ]] || bad+=" [prefix not seen]"
rd_kind 'read -t 0 -u 3 || break'; [[ $R == Z ]] || bad+=" [probe not seen]"
rd_kind "IFS= read -r -d '' -n 9 -t 2 -u 3 v"; [[ -z $R ]] || bad+=" [a timed -d '' taken as safe]"
rd_kind "IFS= read -r -d '' v < f"; [[ $R == N ]] || bad+=" [an untimed -d '' not seen]"
rd_kind 'IFS= read -r "${to[@]}" -u 0 l'; [[ -z $R ]] || bad+=" [array options taken as untimed]"
rd_kind "IFS= read -rt 2 -d '' v"; [[ -z $R ]] || bad+=" [a combined -rt with -d '' taken as untimed]"
rd_kind 'LC_ALL=C command read -r l'; [[ $R == C ]] || bad+=" [prefix on command read not seen]"
s='            if [[ ${LC_ALL[@]@a} == *r* ]]; then'; [[ $s =~ $RO_IF ]] || bad+=" [the readonly branch head not seen]"
for s in '    local LC_ALL=C' '    local IFS= x LC_ALL=C' '    if [[ ${LC_ALL[@]@a} != *r* ]]; then local LC_ALL=C; fi'; do
    [[ $s =~ $PIN_RE ]] || bad+=" [a pin not seen: $s]"
done
for s in '    local LC_ALL=C.UTF-8' '    local LC_ALL=$1' '    LC_ALL=C' '    local LC_ALL=Cx'; do
    if [[ $s =~ $PIN_RE ]]; then bad+=" [taken as a pin: $s]"; fi
done
if [[ -z $bad ]]; then kt_test_pass "samples ok"; else kt_test_fail "${bad# }"; fi

kt_test_start "the scanner on sample functions: the main check and the last-line rule (E)"
# each sample: a function f<N> with one read; want "main E" (1 = flagged)
declare -a SMP=(
    "1 1|IFS=: read -r a b <<< \"\$x\""
    "1 1|IFS= read -r x <<< \"\$v\""
    "1 1|IFS= read -r x < <(printf '%s\\n' \"\$v\")"
    "1 1|IFS=\$'\\x1f' read -r -a A <<<\"\${1#*:}\""
    "1 0|read -r a b <<< \"\$x\""
    "1 0|IFS=\$' \\t\\n' read -r a <<< \"\$x\""
    "1 0|IFS= read -r x < \"\$f\""
    "1 0|IFS=: read -r a b < <(compgen -A function)"
    "0 0|LC_ALL=C IFS=: read -r a b <<< \"\$x\""
    "0 0|IFS= read -r -d '' x <<< \"\$v\""
    "1 1|local i=0 IFS=/|read -r -a d <<< \"\$p\""
    "1 0|local IFS=\$'\\n'|read -r -a d <<< \"\$p\""
    "0 0|local LC_ALL=C|IFS=: read -r a b <<< \"\$x\""
    "0 0|echo \"Error: x (read it with \\\$this.F)\" >&2"
    "1 1|if read -r a <<< \"\$x\"; then :; fi"
    "1 1|read -r a <<< \"\$x\" && :"
    "1 0|IFS= read -rt 2 -d '' v"
    "1 0|case \$k in a) IFS= read -r ans ;; esac"
    "1 0|command read -r l < \"\$f\""
    "1 1|eval \"IFS=: read -r \$v <<< \\\$1\""
    "1 0|printf '%s\"' x; IFS= read -r l < f; echo \"y\""
    "0 0|kk.debug \"the file can't be read\"; x=1"
)
FLAG=() EFLAG=() bad='' i=0
for s in "${SMP[@]}"; do
    i=$(( i + 1 ))
    want=${s%%|*} body=${s#*|}
    L=("f$i() {")
    while [[ $body == *'|'* ]]; do L+=("    ${body%%|*}"); body=${body#*|}; done
    L+=("    $body" "}")
    scan_lines "sample$i"
    got="$([[ -n ${FLAG["sample$i f$i"]+x} ]] && echo 1 || echo 0) $([[ -n ${EFLAG["sample$i f$i"]+x} ]] && echo 1 || echo 0)"
    [[ $got == "$want" ]] || bad+=" [sample $i '${s#*|}': want $want, got $got]"
done
# a `}` line ends the function: a read after it is top level (function ''),
# not pinned by the function's local LC_ALL=C nor filed under its name
FLAG=()
L=("g1() {" "    local LC_ALL=C" "    IFS= read -r a < f" "}" "IFS= read -r top < g")
scan_lines scope1
[[ -n ${FLAG["scope1 "]+x} && -z ${FLAG["scope1 g1"]+x} ]] || bad+=" [a top-level read after a pinned function: flagged=[${!FLAG[*]}]]"
FLAG=()
L=("g2() {" "    :" "}" "while IFS= read -r top; do :; done < g")
scan_lines scope2
[[ -n ${FLAG["scope2 "]+x} && -z ${FLAG["scope2 g2"]+x} ]] || bad+=" [a top-level read filed under the function before it: flagged=[${!FLAG[*]}]]"
if [[ -z $bad ]]; then kt_test_pass "${#SMP[@]} samples + 2 scope cases ok"; else kt_test_fail "${bad# }"; fi
FLAG=() EFLAG=() NSITE=0 NESITE=0

scan

kt_test_start "every read in kklass is in the C locale, untimed -d ''/-N, a probe, or on ALLOW with a reason"
out=''
for k in "${!FLAG[@]}"; do
    [[ -n ${ALLOW[$k]+x} ]] || out+="[$k] ${FLAG[$k]}"$'\n'
done
if (( NSITE == 0 )); then
    kt_test_fail "no read site found: the scan root or the pattern is broken"
elif [[ -z $out ]]; then
    kt_test_pass "$NSITE read sites, ${#FLAG[@]} functions on ALLOW"
else
    kt_test_fail "not in the C locale and not on ALLOW (fix it, or add 'FILE FUNCTION' with the reason):"$'\n'"$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_start "E: every here-string / printf-fed read whose IFS holds no LF or whose rc is used is on EALLOW with a reason"
out=''
for k in "${!EFLAG[@]}"; do
    [[ -n ${EALLOW[$k]+x} ]] || out+="[$k] ${EFLAG[$k]}"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "$NESITE here-string / printf-fed reads, ${#EFLAG[@]} functions on EALLOW"
else
    kt_test_fail "on bash 5.1/5.2 a here-string or printf-fed read whose value ends in a lone lead byte returns 1 and, when IFS holds no LF, keeps the LF (use word splitting under set -f, the default IFS without using the rc, mapfile, an LC_ALL=C prefix, or add 'FILE FUNCTION' to EALLOW with the reason):"$'\n'"$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_start "every ALLOW and EALLOW entry still matches a flagged read (no stale entries)"
out=''
for k in "${!ALLOW[@]}"; do
    [[ -n ${FLAG[$k]+x} ]] || out+="ALLOW $k"$'\n'
done
for k in "${!EALLOW[@]}"; do
    [[ -n ${EFLAG[$k]+x} ]] || out+="EALLOW $k"$'\n'
done
if [[ -z $out ]]; then
    kt_test_pass "${#ALLOW[@]} ALLOW + ${#EALLOW[@]} EALLOW entries, all in use"
else
    kt_test_fail "stale entries (the read moved, was fixed or the function renamed):"$'\n'"$(printf '%s' "$out" | LC_ALL=C sort)"
fi

kt_test_log "156_ReadLocale.sh completed"
