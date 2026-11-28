# layer-dump

A dylib for a running AppKit program on the Mac (`DYLD_INSERT_LIBRARIES`): `kill -USR1 <pid>` writes the view hierarchy and the Core Animation layer tree of every window to `/tmp/layerdump-<pid>.txt` (classes, frames, corner radii, backgrounds, filters with their inputs, SDF effects, all the properties of backdrop / glass / material layers and views).  Used to read where the real ControlCenter takes its material from.

Build on the Mac: `clang -fobjc-arc -dynamiclib -o layerdump.dylib layerdump.m -framework Cocoa -framework QuartzCore`.  For a system program (SIP and AMFI relaxed on the test VM): a copy of its launchd job with `EnvironmentVariables` `DYLD_INSERT_LIBRARIES`, bootstrapped after `launchctl bootout` of the original (`run-cc.sh` does it for ControlCenter).
