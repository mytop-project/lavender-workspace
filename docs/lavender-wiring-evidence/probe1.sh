echo "--- ps (session tree)"; ps -eo pid,ppid,etime,args --forest | grep -v -E "podman|distrobox|grep|probe" | grep -E -A40 "mytop-session" | cut -c1-200 | head -60
echo "--- bus names"; busctl --address="$DBUS_SESSION_BUS_ADDRESS" --no-pager list 2>&1 | head -60
echo "--- wayland globals"; wayland-info 2>&1 | grep -E "^interface" | sed 's/,.*//' | sort | uniq | head -80
