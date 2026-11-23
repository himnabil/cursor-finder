#!/usr/bin/env fish
cd (dirname (status filename))
swift build -c release
