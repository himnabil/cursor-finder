# cursor-finder

Lost your mouse cursor on a multi-screen Mac? Click the menu-bar icon (or press **Ctrl+Opt+Cmd+F**) and the screen the cursor is on lights up: neon border plus pulsing rings converging on the pointer. Every other screen is dimmed and labelled "Cursor is on <screen>".

- Left-click the menu-bar icon: flash. Right-click (or Ctrl-click): menu with **Find Cursor**, **Change Hotkey…** (press the new combo, Esc cancels; needs ⌃, ⌥ or ⌘), **Reset Hotkey to Default**, and Quit. The hotkey is saved between launches.
- No permissions needed. Overlays are click-through and fade after ~2 s.
- Right-click > **Settings…** to change colors, ring count/size/speed/direction, border, center dot, duration and dimming of other screens (live **Preview**, **Reset to Defaults**). Settings persist.
- Test without clicking: `.build/release/CursorFinder --flash`

## Build & run

```fish
./build.fish          # swift build -c release
.build/release/CursorFinder
```

Install as a menu-bar app (builds a bundle into ~/Applications, starts it now and at every login via a LaunchAgent):

```fish
./install.fish
```

Requires macOS 13+ and Xcode command line tools. Colors follow the Neon Phantasm palette.

## License

MIT
