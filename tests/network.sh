#!/bin/sh
set -eu
sdk=build/sdk/_deps/pocketbook-sdk-qt6-src/sdk/SDK-B288/usr/arm-obreey-linux-gnueabi/sysroot/usr/local/include
mkdir -p build
$(pkg-config --variable=libexecdir Qt6Core)/moc src/network.h -o build/moc_network.cpp
g++ -std=c++20 -rdynamic -I"$sdk" "$@" tests/network.cpp src/network.cpp build/moc_network.cpp \
    $(pkg-config --cflags --libs Qt6Gui) -ldl -o build/network-test
QT_QPA_PLATFORM=offscreen build/network-test
