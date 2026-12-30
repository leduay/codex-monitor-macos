#!/bin/zsh
set -eu
cd "${0:A:h}"
source Scripts/config.zsh
swiftc -D TESTING "${swift_options[@]}" "${core_files[@]}" Tests/*.swift "${archives[@]}" -o .build/checks
.build/checks
