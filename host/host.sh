#!/bin/sh
# Browsers start this. The installer puts Node.js in ../node, or writes where it is to node-path.
here=$(cd "$(dirname "$0")" && pwd)
node="$here/../node/bin/node"
[ -x "$node" ] || node=$(cat "$here/node-path" 2>/dev/null)
[ -x "$node" ] || node=node
exec "$node" "$here/host.mjs"
