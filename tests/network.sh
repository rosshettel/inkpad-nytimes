#!/bin/sh
set -eu
sdk=build/sdk/_deps/pocketbook-sdk-qt6-src/sdk/SDK-B288/usr/arm-obreey-linux-gnueabi/sysroot/usr/local/include
mkdir -p build
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/proc/net" "$root/sys/class/net/eth0"
echo 'eth0 00000000 0100000A 0003 0 0 0 00000000' > "$root/proc/net/route"
echo 'usb0 00000000 0100000A 0003 0 0 0 00000000' >> "$root/proc/net/route"
$(pkg-config --variable=libexecdir Qt6Core)/moc src/network.h -o build/moc_network.cpp
g++ -std=c++20 -rdynamic -I"$sdk" -DNETWORK_FS_ROOT="\"$root\"" "$@" tests/network.cpp src/network.cpp build/moc_network.cpp \
    $(pkg-config --cflags --libs Qt6Gui) -ldl -o build/network-test
QT_QPA_PLATFORM=offscreen build/network-test
