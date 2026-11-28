#!/bin/sh
# Mac VM (SIP off, amfi_get_out_of_my_way=1): the real ControlCenter with layerdump.dylib, then a dump with the panel open.
#   sh run-cc.sh start | dump | stop      (stop = Apple's own job back)
L=com.apple.controlcenter; D=$HOME/layer-dump
case "$1" in
start)
  plutil -convert xml1 -o /tmp/$L.dump.plist /System/Library/LaunchAgents/$L.plist
  plutil -replace Label -string com.pearos.ccdump /tmp/$L.dump.plist
  plutil -replace EnvironmentVariables -json "{\"DYLD_INSERT_LIBRARIES\":\"$D/layerdump.dylib\"}" /tmp/$L.dump.plist
  launchctl bootout gui/$(id -u)/$L 2>/dev/null; sleep 1; launchctl bootstrap gui/$(id -u) /tmp/$L.dump.plist; sleep 4; pgrep -lx ControlCenter ;;
dump)
  P=$(pgrep -x ControlCenter); rm -f /tmp/layerdump-$P.txt; kill -USR1 $P; sleep 2; ls -la /tmp/layerdump-$P.txt ;;
stop)
  launchctl bootout gui/$(id -u)/com.pearos.ccdump 2>/dev/null; sleep 1; launchctl bootstrap gui/$(id -u) /System/Library/LaunchAgents/$L.plist; launchctl kickstart gui/$(id -u)/$L; sleep 3; pgrep -lx ControlCenter ;;
esac
