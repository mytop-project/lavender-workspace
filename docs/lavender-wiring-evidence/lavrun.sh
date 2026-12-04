#!/bin/sh
# usage: lavrun.sh RUN LABEL PROBE_SCRIPT [SESSION_SECONDS] [SETTLE_SECONDS]
# Runs inside lavender-f45. Private HOME, private XDG_RUNTIME_DIR, private D-Bus.
RUN=$1; LABEL=$2; PROBE=$3; DUR=${4:-60}; SETTLE=${5:-20}
D=/tmp/lavrun/$RUN
rm -rf "$D"; mkdir -p "$D/home" "$D/bin" "$D/run"; chmod 700 "$D/run"
cat > "$D/bin/dbus-run-session" <<W
#!/bin/sh
shift   # drop the --
exec /usr/bin/dbus-run-session -- sh -c 'printf %s "\$DBUS_SESSION_BUS_ADDRESS" > $D/bus; exec "\$@"' sh "\$@"
W
chmod +x "$D/bin/dbus-run-session"
env -i XDG_DATA_DIRS="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" HOME="$D/home" XDG_RUNTIME_DIR="$D/run" PATH="$D/bin:/usr/local/bin:/usr/bin:/bin" LANG=C.UTF-8 \
  WAYLAND_DISPLAY=/run/user/1000/wayland-1 WLR_BACKENDS=wayland WLR_RENDERER=pixman \
  WLR_RENDERER_ALLOW_SOFTWARE=1 LIBGL_ALWAYS_SOFTWARE=1 \
  timeout "$DUR" mytop-session --native-lavender > "$D/session.log" 2>&1 &
SP=$!
i=0; while [ $i -lt 30 ] && [ ! -s "$D/bus" ]; do sleep 1; i=$((i+1)); done
sleep "$SETTLE"
SOCK=$(ls "$D/run" | grep '^wayland-[0-9]*$' | head -1)
echo "bus=$(cat $D/bus 2>/dev/null) sock=$SOCK" > "$D/info"
export HOME="$D/home" XDG_RUNTIME_DIR="$D/run" DBUS_SESSION_BUS_ADDRESS="$(cat $D/bus)" \
  WAYLAND_DISPLAY="$D/run/$SOCK" QT_QPA_PLATFORM=wayland RUN_DIR="$D" RUN_LABEL="$LABEL"
. /usr/share/mytop-session/mytop-lavender-env
lavender_profile_root nested >/dev/null 2>&1
lavender_enter_environment "$HOME/.local/share/lavender/nested"
export DBUS_SESSION_BUS_ADDRESS="$(cat $D/bus)"
export XDG_CURRENT_DESKTOP=Mytop-Lavender:Mytop:KDE
foot -T "LAVENDER AUDIT run $RUN: $LABEL" sh -c "printf '%s\n' '=== LAVENDER AUDIT run $RUN ($LABEL) -- test window, closes itself ==='; sh '$PROBE' > '$D/probe.log' 2>&1; sleep 15" &
FP=$!
wait $SP 2>/dev/null
kill $FP 2>/dev/null
echo "=== done; session.log ==="; 
# teardown: kill anything still carrying this run's private runtime dir
sleep 1
for p in $(ls /proc 2>/dev/null | grep -E '^[0-9]+$'); do
  tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -qx "XDG_RUNTIME_DIR=$D/run" && [ "$p" != "$$" ] && kill $p 2>/dev/null
done
sleep 1
for p in $(ls /proc 2>/dev/null | grep -E '^[0-9]+$'); do
  tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -qx "XDG_RUNTIME_DIR=$D/run" && [ "$p" != "$$" ] && kill -9 $p 2>/dev/null
done
echo "teardown done"
