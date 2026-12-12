#!/bin/sh
# The Ruby diff for the browser: optcarrot's own pack-for-spinel.rb output vs build/carrot32.rb.
#   tools/ruby-diff.sh > docs/browser.diff     (prints the counts on stderr)
set -e
P=$(cd "$(dirname "$0")/.." && pwd); T=${T:-/tmp/spinel-promo-optcarrot-web}
ruby "$T/optcarrot/tools/pack-for-spinel.rb" | sed "s|$T/optcarrot/examples/Lan_Master.nes|ROM|" > "$T/upstream.rb"
diff -u --label upstream.rb --label carrot32.rb "$T/upstream.rb" "$P/build/carrot32.rb" > "$T/browser.diff" || true
cat "$T/browser.diff"
add=$(grep -c '^+[^+]' "$T/browser.diff" || true); del=$(grep -c '^-[^-]' "$T/browser.diff" || true)
code=$(grep '^+[^+]' "$T/browser.diff" | grep -v -e '^+ *#' -e '^+ *$' | wc -l)
echo "lines added: $add (of which code, without comments and blank lines: $code), lines removed: $del" >&2
