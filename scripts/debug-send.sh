#!/bin/bash
# Sends a debug command to a Breath launched with `-BreathDebug YES` (see Sources/Breath/DebugCommands.swift).
# Example: scripts/debug-send.sh "set displayMode=Toolbar"
cmd="${1:?usage: debug-send.sh <command>}"
osascript -l JavaScript -e "
ObjC.import('Foundation');
\$.NSDistributedNotificationCenter.defaultCenter.postNotificationNameObjectUserInfoDeliverImmediately('io.github.abstrekt.breath.debug', '${cmd//\'/}', \$(), true);
" >/dev/null
