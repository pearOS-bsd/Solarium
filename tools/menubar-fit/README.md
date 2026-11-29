# menubar-fit

Pixel fitting of menu-bar items against a screenshot of the real Mac. Used to match `apps/controlcenter-cocoa`'s status items to the real ControlCenter's (docs/development/CONTROLCENTER-REPLACEMENT.md, 2026-11-29).

Build each tool on the Mac: `clang -fobjc-arc X.m -o X -framework Cocoa`.

Inputs: `/tmp/bg.png` (a `screencapture -x` with the items' owner stopped) and `/tmp/real.png` (with the real items). Rects are screen pixels with the origin at the top left.

| tool | what it does |
|---|---|
| `symfit NAME X Y W H` | finds the best SF Symbol configuration drawn centred in the rect: point size, weight, scale, mode (plain / hierarchical / palette), alpha and a half-pixel offset. The search ranges come from env: `P0`/`P1` (point size), `A0`/`A1` (alpha), `MODES`; `VAR` sets a variable value |
| `textfit "TEXT" X Y W H` | finds the best font (system / menu bar / monospaced digits), size, weight, alpha and origin; `REAL=` names another capture |
| `symsize NAME W H` | lists the symbol configurations whose image has a given size (the frame of a CGDrawingView in a layer dump) |
| `cmpreg A.png B.png X Y W H` | rms and maximum difference of two captures in a rect |

`../layer-dump/sbdump.m`, injected with `DYLD_INSERT_LIBRARIES` (like layerdump), writes each NSStatusItem of a program to `/tmp/sbdump-<pid>.txt` on SIGUSR2: priority, autosave name, length, behavior and window.
