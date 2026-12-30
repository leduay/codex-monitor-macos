#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/config.zsh
bundle="dist/Codex Monitor.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swiftc -O -whole-module-optimization "${swift_options[@]}" "${core_files[@]}" Sources/{App,Design,Views}/*.swift "${archives[@]}" -o .build/CodexMonitor
cp Resources/{Monitor.icns,Zstandard-LICENSE.txt,libsodium-LICENSE.txt} "$app/Resources/"
mkdir -p "$app/Resources/codex-monitor/agents"
cp Resources/Skills/codex-monitor/SKILL.md "$app/Resources/codex-monitor/"
cp Resources/Skills/codex-monitor/agents/openai.yaml "$app/Resources/codex-monitor/agents/"
cp Resources/Info.plist "$app/Info.plist"
/usr/libexec/PlistBuddy -c "Set :LSMinimumSystemVersion $(sw_vers -productVersion | cut -d. -f1).0" "$app/Info.plist"
mv -f .build/CodexMonitor "$app/MacOS/CodexMonitor"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
