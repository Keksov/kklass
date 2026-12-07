#!/usr/bin/env bash
# HereStringBand (2026-12-08 audit) — the string format's fromString reads
# its record with a here-string; a here-string whose payload with its
# newline is 65537..65664 BYTES hangs bash on Git-bash, MSYS2 and Cygwin.
# The generated body reads a record of 16384 characters or more from printf
# instead (one fork, the same added newline); a smaller record keeps the
# here-string (no fork). Pinned:
#   * the generated body: the length guard, the here-string under it, the
#     printf read in its else (the separator spliced inside single quotes);
#   * a small record: fromString / toString round-trip as before;
#   * in a child bash under timeout(1) (a regression must not hang the
#     suite; without one: SKIP: ENV): `Note:1:$B` with B of 65600 bytes
#     (the payload 65603: in the band) — fromString rc 0, the fields exact,
#     toString -> fromString round-trips; loadObjects of that line loads it.
#
# Red on the kklass before the fix: the child times out (rc 124).

KTESTS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../ktests" && pwd)"
source "$KTESTS_LIB_DIR/ktest.sh"

kt_test_init "HereStringBand" "$(dirname "$0")" "$@"

KKLASS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$KKLASS_DIR/kklass.sh"
source "$KKLASS_DIR/kklass_serializable.sh"

TMPD="$(kt_fixture_tmpdir)"

# Exact reader: the instance store, no $( ) trimming. V = the value.
val() { local -n __t_d="${1}_data"; V="${__t_d[$2]-}"; }

defineSerializableClass Note "" ":" string property id property body

kt_test_start "the generated fromString: the here-string under the length guard, printf in its else"
b=${Note_method_body_fromString-}
w1="if (( \${#1} < 16384 )); then IFS=':' read -r id body <<< \${1#Note':'}"
w2="else IFS=':' read -r id body < <(printf '%s\\n' \"\${1#Note':'}\"); fi"
if [[ $b == *"$w1"$'\n'"$w2"* ]]; then kt_test_pass "ok"; else kt_test_fail "body: $b"; fi

kt_test_start "a small record: fromString then toString as before"
Note.new n0
n0.fromString 'Note:7:a b:c' >/dev/null; rc=$?
val n0 id; i=$V; val n0 body; bd=$V
s="$(n0.toString)"
if [[ $rc == 0 && $i == 7 && $bd == 'a b:c' && $s == 'Note:7:a b:c' ]]; then kt_test_pass "ok"; else kt_test_fail "rc=$rc id=[$i] body=[$bd] toString=[$s]"; fi

# B: 65600 bytes of 'ab:c ' (the separator inside the last field), ending in z
printf -v B '%*s' 13120 ''
B=${B// /ab:c }
B=${B%?}z
printf '%s' "$B" > "$TMPD/b.txt"
printf '%s\n' "Note:1:$B" > "$TMPD/rec.txt"

cat > "$TMPD/child.sh" <<'EOF'
source "$1/kklass.sh" && source "$1/kklass_serializable.sh" || exit 3
d=$2
defineSerializableClass Note "" ":" string property id property body || exit 4
val() { local -n __t_d="${1}_data"; V="${__t_d[$2]-}"; }
IFS= read -r -d '' B < "$d/b.txt" || :
Note.new n1
n1.fromString "Note:1:$B" >/dev/null; r1=$?
val n1 id; i1=$V; val n1 body; b1=$V
s=$(n1.toString)
Note.new n2
n2.fromString "$s" >/dev/null; r2=$?
val n2 id; i2=$V; val n2 body; b2=$V
declare -a L=()
loadObjects "$d/rec.txt" Note L >/dev/null; r3=$? n3=$RESULT
b3=''
if (( ${#L[@]} == 1 )); then val "${L[0]}" body; b3=$V; fi
ok() { if [[ $1 == "$B" ]]; then printf y; else printf 'n%s' "${#1}"; fi; }
printf '%s\n' "fromString $r1 $i1 $(ok "$b1")" "roundtrip $r2 $i2 $(ok "$b2") $( [[ $s == "Note:1:$B" ]] && printf y || printf n )" "loadObjects $r3 $n3 $(ok "$b3")"
EOF

rc=''
if kt_need_timeout; then
    "$KT_TIMEOUT" -k 5 120 "$BASH" "$TMPD/child.sh" "$KKLASS_DIR" "$TMPD" > "$TMPD/out" 2> "$TMPD/err"; rc=$?
fi
o=()
[[ -f $TMPD/out ]] && mapfile -t o < "$TMPD/out"

kt_test_start "a 65600-byte body (the band): the child completes under the timeout, nothing on stderr"
if [[ -z $rc ]]; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"
elif [[ $rc == 0 && ! -s $TMPD/err ]]; then kt_test_pass "ok"
else kt_test_fail "rc=$rc (124: the here-string hang) err=[$(head -c 300 "$TMPD/err")]"; fi

kt_test_start "the band: fromString rc 0, id 1, the body exact"
if [[ -z $rc ]]; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"
elif [[ ${o[0]-} == 'fromString 0 1 y' ]]; then kt_test_pass "ok"; else kt_test_fail "[${o[0]-}]"; fi

kt_test_start "the band: toString -> fromString round-trips"
if [[ -z $rc ]]; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"
elif [[ ${o[1]-} == 'roundtrip 0 1 y y' ]]; then kt_test_pass "ok"; else kt_test_fail "[${o[1]-}]"; fi

kt_test_start "the band: loadObjects of the line loads it (rc 0, 1 object, the body exact)"
if [[ -z $rc ]]; then kt_test_pass "SKIP: ENV: $KT_TIMEOUT_WHY"
elif [[ ${o[2]-} == 'loadObjects 0 1 y' ]]; then kt_test_pass "ok"; else kt_test_fail "[${o[2]-}]"; fi

unset B
kt_test_log "154_HereStringBand.sh completed"
