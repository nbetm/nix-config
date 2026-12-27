#!/usr/bin/env bash
#
# Description: Provision the sandbox base image as the mapped user
#
# Layered bakes rerun this on the previous image. Keep every step idempotent.
#
# Set options:
#   e: Stop script if command fails
#   u: Stop script if unset variable is referenced
#   o pipefail: If any command in a pipeline fails it all fails
#
set -euo pipefail

# uv
curl -LsSf https://astral.sh/uv/install.sh | sh

# claude-code
curl -fsSL https://claude.ai/install.sh | bash -s stable
claude_current=$(readlink -f "$HOME/.local/bin/claude")
find "$HOME/.local/share/claude/versions" -mindepth 1 -maxdepth 1 \
    ! -path "$claude_current" -exec rm -rf {} +

# pi
curl -fsSL https://pi.dev/install.sh | PATH="$HOME/.local/bin:$PATH" sh

rm -rf "$HOME/.cache" "$HOME/.npm"

# Shell environment
sed -i 's/^#force_color_prompt=yes$/force_color_prompt=yes/' "$HOME/.bashrc"
# sb pushes this file on create and update
grep -qxF '. ~/.bashrc.sandbox' "$HOME/.bashrc" ||
    printf '\n. ~/.bashrc.sandbox\n' >>"$HOME/.bashrc"
