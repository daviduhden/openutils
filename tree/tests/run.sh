#!/bin/sh
# Behavioral tests for tree(1).  Builds a temporary hierarchy with
# regular files, hidden files, symlinks, fifos, unusual filenames and
# nested directories, then checks option parsing and output.

set -u

TESTS_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH='' cd -- "$TESTS_DIR/../.." && pwd)
TREE=${TREE:-$ROOT/tree/tree}

PASS=0
FAIL=0
FAILED_TESTS=

# Print one human-readable test progress line.
say() {
	printf '%s\n' "$*"
}

# Record a passing test and its label.
ok() {
	PASS=$((PASS + 1))
	printf 'ok %s - %s\n' "$PASS" "$1"
}

# Record a failing test, remember its label, and keep running so the summary
# reports every failure.
notok() {
	FAIL=$((FAIL + 1))
	FAILED_TESTS="$FAILED_TESTS $1"
	printf 'not ok - %s\n' "$1"
}

# Assert that a command exits with the expected status.
assert() {
	desc=$1
	shift
	if "$@" >/dev/null 2>&1; then
		ok "$desc"
	else
		notok "$desc"
	fi
}

# Require command success before matching a literal substring in stdout.
assert_out() {
	desc=$1
	pattern=$2
	shift 2
	if output=$("$@") && printf '%s\n' "$output" | grep -F -q -e "$pattern"; then
		ok "$desc"
	else
		notok "$desc"
		printf '# pattern %s not found in output of %s\n' "$pattern" "$1"
	fi
}

# A failed producer cannot pass a negative assertion on empty output.
assert_not_out() {
	desc=$1
	pattern=$2
	shift 2
	if output=$("$@") && ! printf '%s\n' "$output" | grep -F -q -e "$pattern"; then
		ok "$desc"
	else
		notok "$desc"
	fi
}

# Assert that two strings are byte-identical.
assert_eq() {
	if [ "$2" = "$3" ]; then
		ok "$1"
	else
		notok "$1"
		printf '# expected: %s\n# actual:   %s\n' "$2" "$3"
	fi
}

# Build fixtures for tests that use relative display paths.
work=$(mktemp -d "${TMPDIR:-/tmp}/tree-test.XXXXXX") || exit 1
trap 'rm -rf "$work"' EXIT HUP INT TERM

cd "$work" || exit 1
mkdir -p sub/deep empty
printf 'one\n' >sub/afile
printf 'big\n' >sub/big
touch sub/.hidden
ln -s ../sub/deep sub/lnk
ln -s nowhere sub/broken
mkfifo sub/pipe 2>/dev/null
printf 'a\nb\n' >'sub/with
newline'
touch 'sub/with space'
dd if=/dev/zero of=sub/tenk bs=1024 count=10 2>/dev/null
touch sub/zzz
mkdir sub/wide
touch sub/wide/w1 sub/wide/w2 sub/wide/w3
touch 'sub/quote"name' 'sub/back\slash'

# ------------------------------------------------ basic output
assert_out "lists directory" "afile" "$TREE" .
assert_out "lists nested dirs" "deep" "$TREE" .
assert_eq "report counts" "1 directory, 0 files" \
	"$("$TREE" empty | tail -1)"

assert_out "default hides dotfiles" "afile" "$TREE" sub
assert_not_out "default hides dotfiles (negative)" ".hidden" "$TREE" sub
assert_out "-a shows dotfiles" ".hidden" "$TREE" -a sub

# ------------------------------------------------ options
assert_out "-d shows directories only" "deep" "$TREE" -d sub
assert_not_out "-d hides files" "afile" "$TREE" -d sub
assert_out "-d shows dir symlink" "lnk" "$TREE" -d sub

assert_out "-f prints full path" "sub/afile" "$TREE" -f sub
assert_not_out "-f avoids double slash" "sub//afile" "$TREE" -f sub/

assert_out "-F classifies dirs" "deep/" "$TREE" -F sub
assert_out "-F -d still classifies dirs" "deep/" "$TREE" -F -d sub
assert_out "-F classifies symlink target" "lnk -> ../sub/deep/" \
	"$TREE" -F sub
assert_out "-F classifies fifo" "pipe|" "$TREE" -F sub
assert_out "-F classifies broken link" "broken -> nowhere" "$TREE" -F sub

assert_out "-L 1 limits depth" "sub" "$TREE" -L 1 .
assert_not_out "-L 1 hides nested files" "afile" "$TREE" -L 1 .
assert_out "-L 2 shows nested dirs" "deep" "$TREE" -L 2 sub

mkdir "$work/time-sort"
touch -t 202001010000 "$work/time-sort/aaa"
touch -t 202101010000 "$work/time-sort/zzz"
if output=$("$TREE" -i --noreport -t time-sort); then
	assert_eq "-t sorts newest first" "$(printf 'time-sort\nzzz\naaa')" "$output"
else
	notok "-t sorts newest first"
fi

# size output
assert_out "-s shows size" "10240" "$TREE" -s sub
assert_out "-s -h human size" "10K" "$TREE" -s -h sub
assert_out "--si decimal size" "10k" "$TREE" -s --si sub

# permissions / users / groups / dates
assert_out "-p shows permissions" "drwx" "$TREE" -p sub
assert_out "-u shows user" "$(id -un)" "$TREE" -u sub
assert_out "-g shows group" "$(id -gn)" "$TREE" -g sub
assert_out "-D shows date" "[" "$TREE" -D --timefmt '%Y' sub
assert_out "--timefmt respected" "$(date +%Y)" \
	"$TREE" -D --timefmt '%Y' sub
assert_out "--timefmt implies -D" "$(date +%Y)" \
	"$TREE" --timefmt '%Y' sub
assert_out "-c implies -D" "$(date +%Y)" \
	"$TREE" -c --timefmt '%Y' sub
touch sub/suid
if chmod 4755 sub/suid 2>/dev/null; then
	assert_out "-p shows setuid bit" "rws" "$TREE" -p sub
	chmod 755 sub/suid
fi

# sorting
assert_out "-r reverses" "zzz" "$TREE" -r sub
assert_out "--sort=size largest first" "tenk" \
	"$TREE" --sort=size -s sub
assert_out "--dirsfirst puts dirs first" "deep" \
	"$TREE" --dirsfirst sub

# patterns
assert_out "-P filters files" "afile" "$TREE" -P 'afile' sub
assert_not_out "-P hides non-matching" "big" "$TREE" -P 'afile' sub
assert_out "-I excludes entries" "afile" "$TREE" -I 'big' sub
assert_not_out "-I hides matching" "big" "$TREE" -I 'big' sub
assert_not_out "-I matches symlink targets" "broken" \
	"$TREE" -I 'nowhere' sub
assert_not_out "-I drops symlink by target" "lnk" \
	"$TREE" -I 'deep' sub

# pruning / limits
assert_out "--prune removes empty dirs" "afile" "$TREE" --prune sub
assert_not_out "--prune drops empty" "empty" "$TREE" --prune .
assert_out "--filelimit blocks descent" "exceeds filelimit" \
	"$TREE" --filelimit 2 sub
"$TREE" --filelimit 0 sub >/dev/null 2>&1
assert_eq "--filelimit 0 is rejected" 1 $?
assert_out "--noreport suppresses report" "afile" \
	"$TREE" --noreport sub
assert_not_out "--noreport no report" "director" \
	"$TREE" --noreport sub

# -l follows symlinks
assert_out "-l follows dir symlink" "lnk" "$TREE" -l sub
ln -s . sub/loop 2>/dev/null
assert_out "-l detects loops" "recursive, not followed" "$TREE" -l sub

# filenames with special characters
assert_out "spaces preserved" "with space" "$TREE" sub
assert_out "newlines escaped" "with" "$TREE" sub
assert_out "-q replaces non-printables" "with?newline" "$TREE" -q sub
assert_out "-N prints raw" "with" "$TREE" -N sub
assert_out "-Q quotes names" '"with space"' "$TREE" -Q sub
assert_out "-Q escapes embedded quote" 'quote\"name' "$TREE" -Q sub
assert_out "-Q escapes embedded backslash" 'back\\slash' "$TREE" -Q sub

# JSON
assert_out "-J emits json" '"type":"directory"' "$TREE" -J sub
assert_out "-J report object" '"type":"report"' "$TREE" -J sub
assert_out "-J link target" '"target":"../sub/deep"' "$TREE" -J sub
assert_out "-J escapes newlines" 'with\nnewline' "$TREE" -J sub
assert_out "-J escapes embedded quote" 'quote\"name' "$TREE" -J sub
assert_out "-J escapes embedded backslash" 'back\\slash' "$TREE" -J sub
# Two aliases to a directory outside the root share one visited identity.
mkdir -p aliases alias-target
touch alias-target/leaf
ln -s ../alias-target aliases/first
ln -s ../alias-target aliases/second
assert_out "text opens a directory alias operand" "leaf" \
	"$TREE" aliases/first
assert_out "JSON opens a directory alias operand" '"name":"leaf"' \
	"$TREE" -J aliases/first
assert_not_out "text skips nested aliases without -l" "leaf" \
	"$TREE" --prune aliases
assert_not_out "JSON skips nested aliases without -l" '"name":"leaf"' \
	"$TREE" -J --prune aliases
assert_out "text follows an accepted alias with -x" "leaf" \
	"$TREE" -lx aliases
assert_out "JSON follows an accepted alias with -x" '"name":"leaf"' \
	"$TREE" -Jlx aliases
assert_out "JSON follows the first directory alias" \
	'"name":"first","target":"../alias-target","contents":[' "$TREE" -Ji -l aliases
assert_not_out "JSON does not expand an already visited directory alias" \
	'"name":"second","target":"../alias-target","contents":[' "$TREE" -Ji -l aliases
assert_not_out "JSON --filelimit blocks nested descent" '"name":"afile"' \
	"$TREE" -J --filelimit 2 sub
assert_out "JSON --filelimit keeps directory object" '"name":"sub"' \
	"$TREE" -J --filelimit 2 sub

# Keep the link object when its target exceeds the entry limit.
mkdir -p fl/holder
ln -s ../../sub/wide fl/holder/link
assert_out "JSON -l shows followed link" '"name":"link"' \
	"$TREE" -J -l --filelimit 2 fl
assert_not_out "JSON --filelimit limits followed symlink contents" \
	'"name":"w1"' "$TREE" -J -l --filelimit 2 fl

assert_out "text filelimit counts filtered entries" "3 entries exceeds filelimit" \
	"$TREE" --filelimit 2 sub/wide
assert_out "JSON emits metadata for a file operand" '"size":' \
	"$TREE" -Js sub/afile

# Exercise regular output and early rejection of special files.
"$TREE" -o "$work/out.txt" sub 2>/dev/null
assert "output file written" [ -s "$work/out.txt" ]
assert_out "output file has content" "afile" grep . "$work/out.txt"

ln -s "$work/out-target" "$work/out-link"
"$TREE" -o "$work/out-link" sub >/dev/null 2>&1
assert_eq "-o refuses a symlink" 1 $?
assert "-o did not create the symlink target" [ ! -e "$work/out-target" ]

mkfifo "$work/out-fifo" || exit 1
"$TREE" -o "$work/out-fifo" sub >/dev/null 2>&1
assert_eq "-o refuses a FIFO" 1 $?
assert "-o preserves the FIFO" [ -p "$work/out-fifo" ]

# Parse the complete JSON document when core Perl is available.
if command -v perl >/dev/null 2>&1; then
	if "$TREE" -J --prune -L 1 sub >"$work/tree.json"; then
		# The dollar-prefixed variables belong to Perl.
		# shellcheck disable=SC2016
		assert "JSON depth boundary keeps directories" perl -MJSON::PP -0777 -ne '
			my $top = decode_json($_);
			exit !(grep { $_->{name} eq "deep" && !exists $_->{contents} }
			    @{ $top->[0]{contents} });
		' "$work/tree.json"
	else
		notok "JSON depth boundary command succeeded"
	fi
fi

# error handling
"$TREE" /nonexistent-tree-test >/dev/null 2>&1
assert_eq "nonexistent root exits 2" 2 $?
output=$("$TREE" /nonexistent-tree-test 2>/dev/null)
status=$?
assert_eq "nonexistent root diagnostic command exits 2" 2 "$status"
case $output in
*"error opening dir"*) ok "nonexistent root reported" ;;
*) notok "nonexistent root reported" ;;
esac

# A nested unreadable directory makes the text output fail (not root).
mkdir -p sub/noread
touch sub/noread/inside
chmod 000 sub/noread
if [ "$(id -u)" -ne 0 ]; then
	output=$("$TREE" sub 2>/dev/null)
	assert_eq "nested unreadable dir exits 2" 2 $?
	case $output in
	*"error opening dir"*) ok "nested unreadable dir reported" ;;
	*) notok "nested unreadable dir reported" ;;
	esac

	# Read permission permits listing names, but stat needs search access.
	mkdir nosearch || exit 1
	touch "nosearch/$(printf 'x\001y')" || exit 1
	chmod 400 nosearch || exit 1
	output=$("$TREE" -N nosearch 2>&1 >/dev/null)
	status=$?
	chmod 700 nosearch || exit 1
	assert_eq "entry metadata error exits 2" 2 "$status"
	case $output in
	*'nosearch/x\001y:'*) ok "-N keeps names escaped on stderr" ;;
	*) notok "-N keeps names escaped on stderr" ;;
	esac
fi
chmod 755 sub/noread

# option combinations
assert_out "-d -L 1 shows nested dirs" "sub" "$TREE" -d -L 1 .
assert_not_out "-d -L 1 hides deep files" "afile" "$TREE" -d -L 1 .
assert_out "-a -I shows dotfiles not ignored" ".hidden" "$TREE" -a -I 'nomatch*' sub
assert_out "-s -h -D combine" "10K" "$TREE" -s -h -D --timefmt '%Y' sub
assert_out "--dirsfirst -r reverses within groups" "zzz" \
	"$TREE" --dirsfirst -r sub
assert_out "-f -L 1 shows full paths at depth" "sub/afile" "$TREE" -f -L 1 sub
assert_out "-J -d reports dirs only" '"directories":' "$TREE" -J -d sub
assert_out "-a -P matches hidden files" ".hidden" "$TREE" -a -P '.hidden' sub
assert_out "--prune -P keeps matching files" "afile" \
	"$TREE" --prune -P 'afile' .
assert_not_out "--prune -P drops non-matching" "big" \
	"$TREE" --prune -P 'afile' .

# multiple roots
assert_out "multiple roots listed" "afile" "$TREE" sub empty

# ------------------------------------------------ locale
# The interface is English-only and behaviour is deterministic: the
# locale environment variables must not change output, sorting, the
# decimal separator or line drawing.  tree deliberately selects
# en_US.UTF-8 itself.
dd if=/dev/zero of=sub/halfk bs=1536 count=1 2>/dev/null

assert_out "human size uses '.' decimal point" "1.5K" \
	"$TREE" -s -h sub

ref=$(LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 "$TREE" -s -h sub)
assert_eq "output stable under LC_ALL=en_US.UTF-8" "$ref" \
	"$(LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 "$TREE" -s -h sub)"

for lc in C POSIX de_DE.UTF-8 es_ES.UTF-8 fr_FR.UTF-8 zz_ZZ.NOPE; do
	assert_eq "output stable under $lc" "$ref" \
		"$(LC_ALL=$lc LANG=$lc LC_MESSAGES=$lc "$TREE" -s -h sub)"
done

assert_eq "output stable with locale variables unset" "$ref" \
	"$(env -u LANG -u LC_ALL -u LC_MESSAGES -u LANGUAGE \
		"$TREE" -s -h sub)"

LC_ALL=de_DE.UTF-8 LANG=de_DE.UTF-8 "$TREE" sub 2>/dev/null |
	grep -q "director"
assert_eq "report is English under de_DE.UTF-8" 0 $?

LC_ALL=de_DE.UTF-8 LANG=de_DE.UTF-8 "$TREE" --help >/dev/null 2>&1
assert_eq "--help works under de_DE.UTF-8" 0 $?

if locale -a 2>/dev/null | grep -qi 'en_US.*utf.*8'; then
	assert_out "UTF-8 box drawing when locale available" \
		"$(printf '\342\224\234')" "$TREE" sub
fi

say
say "pass: $PASS  fail: $FAIL"
if [ "$FAIL" -gt 0 ]; then
	say "failed tests:$FAILED_TESTS"
	exit 1
fi
exit 0
