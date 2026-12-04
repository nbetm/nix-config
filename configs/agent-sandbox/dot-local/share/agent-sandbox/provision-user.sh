#!/usr/bin/env bash
#
# Description: Provision the agent-sandbox base image as the mapped user
#
# A layered bake runs this script again on the image it built last time.
# Every step has to be safe to repeat.
#
# Set options:
#   e: Stop script if command fails
#   u: Stop script if unset variable is referenced
#   o pipefail: If any command in a pipeline fails it all fails
#
set -euo pipefail

# uv
curl -LsSf https://astral.sh/uv/install.sh | sh

# claude-code (native install)
curl -fsSL https://claude.ai/install.sh | bash -s stable
# The installer leaves older versions in place
CLAUDE_CURRENT=$(readlink -f "$HOME/.local/bin/claude")
find "$HOME/.local/share/claude/versions" -mindepth 1 -maxdepth 1 \
    ! -path "$CLAUDE_CURRENT" -exec rm -rf {} +
rm -rf "$HOME/.cache"

# Shell environment
sed -i 's/^#force_color_prompt=yes$/force_color_prompt=yes/' "$HOME/.bashrc"
# `agent-sandbox create` and `update` push this file from the host's
# ~/.config/agent-sandbox/bashrc
grep -qxF '. ~/.bashrc.agent-sandbox' "$HOME/.bashrc" ||
    printf '\n. ~/.bashrc.agent-sandbox\n' >>"$HOME/.bashrc"
