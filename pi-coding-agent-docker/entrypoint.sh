#!/usr/bin/env bash

# Install recommended pi extension modules. Idempotent: a module is only
# installed when its node_modules directory is missing, so already-installed
# modules (persisted in the volume) are not reinstalled.
PI_AGENT_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
PI_MODULES=(
    # rpiv-todo is a good TODO tool, although its default instructions don't
    # personally match my workflow and I had to customize them.
    "@juicesharp/rpiv-todo"
    # model-aware compaction allows you to run compaction at no/low
    # reasoning-level or redirect compaction into a smarter model, which is
    # critical when the agent gets stuck unable to do compaction.
    "@pinet/model-aware-compaction"
    # modelctl provides runtime model discovery, and logs the data into its own
    # `modelctl.json` file. It also provides compaction thinking-levels like
    # model-aware-compaction.  May be redundant, need to consider further.
    "pi-modelctl"
    # pi-introspect allows the agent to know about its own model settings.
    "pi-introspect"
)
for pkg in "${PI_MODULES[@]}"; do
    if [ ! -d "$PI_AGENT_DIR/npm/node_modules/$pkg" ]; then
        pi install "npm:$pkg" || echo "warning: failed to install $pkg" >&2
    fi
done

tmux new-session -d -s bash /bin/bash
tmux new-session -s pi pi
