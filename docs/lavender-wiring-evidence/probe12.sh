B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
echo "--- plasma-keyboard installed?"; rpm -q plasma-keyboard 2>&1 | head -1; ls /usr/bin | grep -i -E "plasma-keyboard|maliit" | head -3
echo "--- klipper before"; $B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents 2>&1 | head -1
( GDK_BACKEND=wayland timeout 8 python3 /tmp/lavrun/clip.py > $RUN_DIR/clip.log 2>&1 & ); sleep 3
echo "--- klipper after a foreign client owns the selection"; $B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents 2>&1 | head -1
$B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardHistoryItem i 0 2>&1 | head -1
echo "--- clip client log"; head -3 $RUN_DIR/clip.log | cut -c1-160
echo "--- tablet/form factor consumers"; $B list 2>/dev/null | awk '{print $1}' | grep -i -E "KWin|keyboard|tablet" | head
