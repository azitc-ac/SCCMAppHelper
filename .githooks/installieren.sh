#!/bin/sh
# Activates the repository hooks: writes a small caller per hook into
# .git/hooks that runs the versioned script under .githooks/. Changes to the
# hooks take effect without installing again. Once per working copy:
#
#     sh .githooks/installieren.sh
#
# pre-commit: raises the last number of VERSION with every commit.
set -e
ziel="$(git rev-parse --git-common-dir)/hooks"
mkdir -p "$ziel"
for hook in pre-commit; do
    printf '#!/bin/sh\nexec "$(git rev-parse --show-toplevel)/.githooks/%s" "$@"\n' "$hook" > "$ziel/$hook"
    chmod +x "$ziel/$hook"
    echo "installed: $ziel/$hook -> .githooks/$hook"
done
