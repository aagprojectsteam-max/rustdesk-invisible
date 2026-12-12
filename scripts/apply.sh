#!/usr/bin/env bash
# Apply the "invisible sessions" patches to a clean RustDesk checkout.
#
# Usage:
#   bash scripts/apply.sh /path/to/rustdesk
#
# The target must be a RustDesk checkout at commit 573e6a6 (the base these
# patches were generated against) with submodules initialised.

set -euo pipefail

TARGET="${1:-}"
if [[ -z "$TARGET" ]]; then
  echo "usage: $0 /path/to/rustdesk" >&2
  exit 1
fi

if [[ ! -d "$TARGET" ]]; then
  echo "error: $TARGET is not a directory" >&2
  exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCHES="$HERE/../patches"

cd "$TARGET"

for p in "$PATCHES"/*.patch; do
  echo "==> applying $(basename "$p")"
  git apply --verbose "$p"
done

echo
echo "Done. Changed files:"
git --no-pager diff --stat
