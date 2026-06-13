#!/usr/bin/env bash
# pre-push hook: warn if docs/spec.md is newer than the rendered HTML.
# Does NOT block the push. Warning only.

if [ -f "docs/spec.md" ] && [ -f "pages/index.js" ]; then
  if [ "docs/spec.md" -nt "pages/index.js" ]; then
    echo ""
    echo "WARNING: docs/spec.md is newer than pages/index.js (rendered HTML)."
    echo "Run /render on the markdown to regenerate, or push anyway."
    echo ""
  fi
fi

exit 0
