#!/bin/bash
# Hand off to the signed disk image. Finder handles installation and replacement.
set -euo pipefail
open "https://github.com/falling-duke/ripcord/releases/latest/download/Ripcord.dmg"
echo "Open Ripcord.dmg and drag Ripcord to Applications. Quit the old version first."
