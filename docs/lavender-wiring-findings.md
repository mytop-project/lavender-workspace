# Lavender wiring findings (nested session on Carabiner)

Test bed: Fedora 45 distrobox `lavender-f45`, packages `lavender-session-0.1-16.1`, `mytop-compositor-0.1-16.1`, `lavender-shell-6.8.3-1.lavender.1.1`, stock `plasma-workspace-6.8.3`; the full KDE set installed with no upgrades or removals (dnf log checked). Runs 1-2 saw 0.1-15.1; run 7 re-verified on 16.1.
Method: `mytop-session --native-lavender` nested on the host's Wayland display, software rendering, private `HOME`, private `XDG_RUNTIME_DIR`, private D-Bus (`dbus-run-session`), labeled `foot` window, 60 s per run. Harness and raw logs: `lavender-wiring-evidence/` (runs 1-7, `lavrun.sh`, `probe*.sh`, `prototype/`).
Evidence level: **O** = observed in a run, **P** = prototype fix verified in a run, **R** = read from source/audit only, **U** = not exercised.
Not seen: any rendered pixels. No screenshot path exists (Carabiner has no public capture, Spectacle needs KWin). "App alive" means the process ran 14 s with no fatal stderr; window mapping was not observed.

## Session-side findings (mine to fix, after `review/lavender-parallel` is green)

| # | Component | Symptom | Root cause | Fix | Status |
|---|---|---|---|---|---|
| S1 | Config isolation | Shell, kded, portals, KCMs wrote under `~/.local/share/lavender/nested/{config,data,state,cache}`; D-Bus private | `mytop-lavender-env` | none needed | OK (O, run 2 env dump). Stock `kwinrc`/`kwinrulesrc` mtimes changed during runs: attributed to the host KWin handling the outer window closing (inferred, not proven) |
| S2 | Writes into real `$HOME` | `~/.gtkrc-2.0` (Breeze GTK2 theme) and `~/.var/app/<flatpak>/plasma-browser-integration-host` appeared in the private HOME | kde-gtk-config and the browser-integration kded modules write by `$HOME`, not XDG. `HOME` is deliberately unchanged | In a real session this overwrites the user's stock-Plasma `~/.gtkrc-2.0`. Options: disable `gtkconfig` in Lavender's `kded6rc` default (GTK3/4 still use XDG, but then GTK2 and the GTK theme sync stop), or leave and accept. **Needs a decision** | O (run 7). Open |
| S3 | Autostart / background services | Not started: Power Devil, kaccess, gmenudbusmenuproxy, xembedsniproxy, session-restore | Stock Plasma starts these via `plasma-workspace.target` systemd user units and `/etc/xdg/autostart`; Lavender runs neither | New `mytop-lavender-autostart` (XDG autostart honoring OnlyShowIn/NotShowIn/TryExec, skips shell, polkit agent, PAM/session-restore), started from `mytop-lavender-shell` | FIXED on `review/lavender-wiring` (`desktop-linux/mytop-lavender-autostart`, called from `mytop-lavender-shell`; the nested preview skips Power Devil unless `LAVENDER_AUTOSTART_POWER=1`). Script run in the container, run 8: `org.kde.Solid.PowerManagement`, `org.kde.kaccess`, `org.kde.kappmenu` appear. The shell-wrapper hook itself is syntax-checked only |
| S4 | KSplash | `org.kde.KSplash` activation runs `plasma_waitforname` that never returns; libdbus assertion `pending != NULL` logged by plasmashell | No splash service in Lavender | Ship a Lavender-share `org.kde.KSplash.service` with `Exec=/usr/bin/true` | FIXED (service installed under Lavender's share dir); run 8 with the repo file: no stuck helper. The libdbus assertion still prints (cosmetic) |
| S5 | Nested teardown | Activated services outlive the preview (kaccess, gmenudbusmenuproxy, kdeconnectd found after a run) | `dbus-run-session` ends only its direct child | Nested launcher should kill its process group / use a subreaper. My harness kills by runtime dir | O. Open |
| S6 | Polkit agent | Not started in nested; direct logins start it via `--polkit-agent` | By design for nested | Not run here: would register for the host's real login session beside the stock agent | U. Needs VM or real login |
| S7 | XWayland | None in nested, so `xembedsniproxy`: "failed to claim ownership of Systray Manager" | `--xwayland` only for direct logins | none | O; direct-login path U |
| S8 | Portal backends | `Settings` read works (color-scheme, accent) through the KDE backend; ScreenCast, Screenshot and RemoteDesktop absent as configured. But `GlobalShortcuts` (v1) and `InputCapture` are still advertised although `org.kde.kglobalaccel` and KWin EIS do not exist | `mytop-lavender-portals.conf` maps only three interfaces; `default=gtk`. Which backend serves FileChooser was not verified | Add `GlobalShortcuts=none`, `InputCapture=none` (until C1/C2 land) and an explicit FileChooser mapping | FIXED in `mytop-lavender-portals.conf` (`GlobalShortcuts=none`, `InputCapture=none`); NOT run-tested because Lavender's share dir wins over any overlay; CI only checks the file installs. FileChooser mapping still open |
| S9 | systemsettings KWin modules | Test bed has 12 KWin-only KCM plugins (`kcm_kwin_*`, `kcm_kwindecoration`, `kcm_kwintabbox`, `kcm_virtualkeyboard`, `kcm_nightlight`, ...); the mouse KCM logs `Error getting device list from KWin` | Stock `kwin` package installed, stock systemsettings lists its KCMs | Shadow `.desktop` files do NOT work (kcmshell6 still lists all 13). Instead ship `[KDE Control Module Restrictions]` in Lavender's `etc/xdg/kdeglobals`; `KAuthorized::authorizeControlModule` returns false for them (tested in a scratch home). Source check (`systemsettings` `app/kcmmetadatahelpers.h:58,123` and `app/ModuleView.cpp:253`): both the page list and the module loader call `KAuthorized::authorizeControlModule(pluginId)`, so the pages are dropped and refuse to load there. `kcmshell6 <id>` does not check it and still opens; that is expected. Not seen on screen (no rendering) | O (listing, run 3); fix U |
| S10 | plasma-welcome | `kded_plasma_welcome` launched `plasma-welcome` in a fresh Lavender profile | First-run logic | Seed `plasma-welcomerc` in Lavender's config root | FIXED (`etc/xdg/plasma-welcomerc` with `LastSeenVersion=99.0.0` in Lavender's prefix); run 8: no `plasma-welcome` process |
| S11 | Version skew | dnf installed kscreen, bluedevil, plasma-nm, systemmonitor, krdp, discover, vault, thunderbolt, disks, firewall, welcome, gtk-config at **6.8.4** beside 6.8.3 libkscreen/plasma-pa/workspace; `kwin` 6.8.3 pulled in | Fedora repo state | Ask the user whether the Bazzite layering should pin 6.8.3 | O |

## Compositor-facing findings (sent to `carabiner-kwin-gaps`; no code here)

| # | Component | Symptom | Root cause | Carabiner change | Status |
|---|---|---|---|---|---|
| C1 | KGlobalAccel | `org.kde.kglobalaccel` has no owner; `kcm_notifications` and Power Devil log "Couldn't start kglobalaccel"; shortcut KCM empty | `kglobalacceld-6.8.3` ships only `libKGlobalAccelD.so`; no standalone host, no platform plugin dir | A host process plus key feed (audit G2) | O (runs 3, 4, 7) |
| C2 | `org.kde.KWin` | Absent. Mouse/touchpad KCMs fail, Spectacle refuses, shell `activeOutputName` falls back | Not provided | Minimal object set or per-consumer replacements (audit G3/G7/G8) | O |
| C3 | Output management | `kscreen-doctor -o` prints nothing in 8 s; `kcm_kscreen` opens with no outputs | `zwlr_output_manager_v1`, `kde_output_device_v2` and `kde_output_management_v2` absent | Audit G1 | O (runs 4, 7) |
| C4 | DPMS | Power Devil: "Watching for DPMS state changes unimplemented" | No `zwlr_output_power_manager_v1` / `org_kde_kwin_dpms` | Add output power management | O (run 4) |
| C5 | Screen saver / idle lock | `org.freedesktop.ScreenSaver`, `org.kde.screensaver` absent (video players cannot inhibit; no idle auto-lock host) | KSldApp lived in KWin | D-Bus shim or Carabiner-owned names (audit G5) | O |
| C6 | Text input | foot: "text input interface not implemented; IME will be disabled" | `zwp_text_input_manager_v3`, input-method, virtual-keyboard absent | Needed for IME and on-screen keyboard | O |
| C7 | Clipboard manager | Klipper owns its name but no `zwlr_data_control`/`ext_data_control` global exists, so clipboard history cannot observe selections | Globals absent | Add data-control (functional failure inferred, not tested) | O (global), R |
| C8 | Popups | `org_kde_plasma_shell` absent | Audit G6 | Popup/OSD placement | O (global); visual U |
| C9 | Screen casting | `zkde_screencast_unstable_v1` absent; portal ScreenCast off by config; Spectacle: "On Wayland, Spectacle requires KDE Plasma's KWin compositor"; KRDP not run | Audit G7 | Capture route | O (Spectacle), U (krdp) |
| C10 | Other missing globals | `wp_presentation`, `xdg_toplevel_icon_manager_v1`, `zwp_tablet_manager_v2`, `zwp_keyboard_shortcuts_inhibit_manager_v1`, `wp_security_context_manager_v1` | Not implemented | Lower priority | O (run 7) |
| C11 | Present and good | `ext_idle_notifier_v1`, `zwp_idle_inhibit_manager_v1`, `kde_output_order_v1`, `zwlr_layer_shell_v1`, `xdg_activation_v1`, xdg-decoration | | | O |

## Component table

| Component | Result | Evidence |
|---|---|---|
| Shell, panel | plasmashell up and scriptable about 1 s after the 25 s settle; bottom panel: kickoff, taskmanager, systemtray, digitalclock | O runs 2, 4 (`evaluateScript`) |
| System tray | `StatusNotifierWatcher` up, host registered; 0 items at start; `kdeconnect-indicator` registered 1 item. Tray applets configured: kdeconnect, vault, volume, battery, brightness, keyboardlayout, clipboard, devicenotifier, notifications, networkmanagement, printmanager, ... | O run 5 |
| Notifications / OSD | `Notify` returned id 1; server "Plasma / KDE / 6.8.3"; `org.kde.osdService` object present. Rendering not seen | O runs 3, 4 |
| KRunner | Activatable; owned the name after one call | O run 4 |
| Launcher menu | `activateLauncherMenu` returned without error; rendering not seen | O run 3 |
| KGlobalAccel | Absent | C1 |
| KScreen | Absent backend | C3 |
| Power Devil | Not started by the session (S3). Started by the prototype: owns `org.kde.Solid.PowerManagement`; test bed has no UPower and system-bus peer credentials fail, so no session backend ("Could not load a session backend") — container artifact | O/P runs 4, 6 |
| Bluedevil | kded module loaded, `obexd` activated; no Bluetooth hardware exercised | O run 3 |
| plasma-nm | kded `networkmanagement` loaded, `org.kde.plasmanetworkmanagement` up, KCM alive | O runs 3, 4 |
| Audio (plasma-pa) | **U**: test bed has no PipeWire daemon; host socket refused | run 5 |
| Polkit agent | **U** (S6) | |
| Portals | S8; `xdg-desktop-portal`, `-kde`, `-gtk`, kwallet backend activated | O run 1 |
| kded6 | 33 modules loaded; `org.freedesktop.systemd1` activation fails (no user systemd on the private bus), soft | O runs 1, 3 |
| KWallet | `ksecretd`, `org.freedesktop.secrets` and the kwallet portal up; PAM auto-unlock U | O |
| KDE Connect | `kdeconnectd` activated by plasmashell; `kdeconnect-app` alive | O |
| KRDP, Firewall, kdeplasma-addons widgets | **U** | |
| systemsettings, kinfocenter, plasma-systemmonitor, discover, kwalletmanager, KCMs (kscreen, bluetooth, network, audio, power, keys, colors, mouse, notifications) | Alive 14 s each. Errors: KWin device list (S9), kglobalaccel (C1), UPower/udisks/bolt missing in the container; discover skips KWin KNS backends (good) and fwupd auth fails | O run 3, `run3/apps/*.log` |
| Dolphin, Konsole, Kate, Gwenview, Okular, Ark, KCalc | Alive, no fatal stderr (Kate forks to the background by design) | O run 3 |
| Spectacle | Refuses to run: needs KWin | C9 |
| Session management / logout | Not invoked on purpose: `org.kde.Shutdown` goes through `plasma-shutdown` and the host's systemd user manager, which the shared test bed would reach | U |

## Only works in software rendering / never run on hardware
Everything above ran with pixman rendering inside an outer window. Not exercised: real outputs and multi-monitor, touch, direct login (`--polkit-agent`, XWayland, logind lock-before-sleep, idle lock), audio, Bluetooth, battery/UPower, session logout and restore, screen casting, any rendered pixel.

## Re-check on Carabiner 0.1-20.1 (runs 9-11, fresh scratch homes)

Build under test: `mytop-compositor`/`lavender-session` 0.1-20.1, `lavender-shell` 6.8.3 lavender.2.1, stock 6.8.3/6.8.4 mix as before. The compositor now ships the shortcut host, form-factor, virtual-keyboard, output-management and data-control protocols, but only on the private shell connection, and the packaged shell patch has no consumer for any of them (grep of `lavender-workspace-mytop.patch`: only the lock, toplevel, workspace and logout protocols). Evidence: `docs/lavender-wiring-evidence/run9-11`.

| Finding | Now | Evidence |
|---|---|---|
| S1 config isolation | Fixed, unchanged | run 9 |
| S2 `$HOME` leaks | Still open: `.gtkrc-2.0` and `.var` appear in the scratch home | run 9 |
| S3 autostart | Fixed. Runner started gmenudbusmenuproxy, kaccess, nvidia-settings-load (host driver helper, also stock Plasma behavior), kdeconnectd, xembedsniproxy; Power Devil skipped in nested | run 9 session log |
| S4 KSplash | Fixed: service present and activatable. The libdbus assertion text was not re-checked | run 9 |
| S5 teardown orphans | Not re-tested; my harness still reaps | n/a |
| S6 polkit agent, S7 XWayland | Not exercised | n/a |
| S8 portals | Fixed: interfaces now exclude GlobalShortcuts, InputCapture, ScreenCast, Screenshot, RemoteDesktop. FileChooser mapping still open | run 9 |
| S9 KWin KCMs listed | Still open: `kcmshell6 --list` shows 11 KWin entries | run 10 |
| S10 welcome seed | Not re-observed on 20.1 (fixed in run 8) | run 8 |
| S11 version skew | Still open | run 9 |
| C1 KGlobalAccel | Still open: `org.kde.kglobalaccel` has no owner. The protocol host exists; the Qt helper hosting `KGlobalAccelD` and a consumer in the shell are missing | run 9 |
| C2 `org.kde.KWin`, tablet mode | Still open: no owner, `TabletModeManager` unanswered; `mytop_form_factor_v1` is unconsumed | run 9 |
| C3 output management | Still open: `kscreen-doctor -o` prints nothing | run 9 |
| C4 DPMS | Not re-tested | n/a |
| C5 screen saver | Bridge written (`packaging/fedora45/lavender-extras`, subpackage `lavender-screensaver-bridge`). It activates on demand (also requested by the KDE portal backend), returns cookies and forwards to Power Devil. Whether Power Devil then holds the inhibition could not be confirmed: in the test bed Power Devil reports no inhibition even for a direct caller. `org.kde.screensaver` and idle auto-lock remain open | runs 10, 11 |
| C6 text input | Fixed for applications: `zwp_text_input_manager_v3` v1 on the public socket | run 9 |
| C7 clipboard | Klipper set/get works. With a foreign client holding the selection (run 12), Klipper did not pick it up: data-control is not working end to end here (the client owning the selection was not independently confirmed) | runs 10, 12 |
| C8, C9, C10 | Still open (no `org_kde_plasma_shell`, screencast, presentation-time, tablet, shortcuts-inhibit, security-context globals) | run 9 |
| C11 | Unchanged | run 9 |

### Blocked on shell-side work (not started)
Every item whose compositor half now exists on the private connection needs a consumer inside plasmashell, which is the only holder of that connection: hosting `KGlobalAccelD` with a platform plugin for `mytop_global_shortcuts_v1`; a `org.kde.KWin.TabletModeManager` and virtual-keyboard facade from `mytop_form_factor_v1` and `mytop_virtual_keyboard_v1`; a libkscreen backend for the output-management protocol; and the clipboard check. These are C++ patches to the shell, built only by the RPM workflow, and need a rebuilt workspace to test. Session-script items are left as notes while the session files move to `lavender-session`: decide S2, run the autostart helper's list through review, extend teardown (S5).

### Known gaps reported for the 0.1-20.1 build, as tested
1. No `org.kde.KGlobalAccel` / `org.kde.KWin` bus names: **still fails** (run 9).
2. plasma-keyboard (installed, 6.8.3): typing not testable without rendered output; text-input v3 itself is served. **Not verified.**
3. data-control: **still fails** end to end (run 12, see C7).
4. Tablet switch only after first event: not testable in the nested run (no tablet-mode switch).
5. No real Plasma/KWin consumer: confirmed, nothing in the packaged shell binds the new private protocols.

## Testing `lavender-screensaver-bridge` in a session

What it is: a small Python/Gio service in the `lavender-screensaver-bridge` subpackage, started by D-Bus activation from `/usr/lib/lavender/share/dbus-1/services/org.freedesktop.ScreenSaver.service`. It owns `org.freedesktop.ScreenSaver` on `/ScreenSaver` and `/org/freedesktop/ScreenSaver`.

- `Inhibit(app, reason)` returns a cookie and forwards to `org.freedesktop.PowerManagement.Inhibit.Inhibit` (Power Devil). `UnInhibit(cookie)` releases it. A holder that leaves the bus is released through `NameOwnerChanged`.
- `Lock()` runs `loginctl lock-session`. `GetActive`/`SetActive` return false, `Throttle` returns 0.

Check in a Lavender session (from a terminal inside it):

```bash
gdbus call --session -d org.freedesktop.ScreenSaver -o /org/freedesktop/ScreenSaver -m org.freedesktop.ScreenSaver.Inhibit test "bridge check"   # prints (uint32 N,)
busctl --user list | grep -E 'ScreenSaver|Solid.PowerManagement'   # both names present
qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/PolicyAgent org.kde.Solid.PowerManagement.PolicyAgent.ListInhibitions
gdbus call --session -d org.freedesktop.ScreenSaver -o /org/freedesktop/ScreenSaver -m org.freedesktop.ScreenSaver.UnInhibit N
```

Known limit: in the test bed, Power Devil showed no inhibition even for a direct caller (no session backend), so the effect on Power Devil is not confirmed. Only the bridge's own cookie handling is. Do not call `Lock` on a shared host: it locks the real login session.
