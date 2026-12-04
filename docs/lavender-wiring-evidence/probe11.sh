MYTOP_LAVENDER_NESTED=1 LAVENDER_AUTOSTART_POWER=1 sh /tmp/lavproto3/mytop-lavender-autostart >/dev/null 2>&1
sleep 8
python3 /tmp/lavrun/client2.py 2>&1 | head
