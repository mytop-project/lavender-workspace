<!--
SPDX-FileCopyrightText: 2026 Mytop contributors
SPDX-License-Identifier: GPL-2.0-or-later
-->

# Carabiner protocol additions: design notes

Companion to `kwin-dependency-audit.md`. These are proposals for
`mytop-project/mytop-compositor`; nothing here is implemented and the compositor
repo was not modified. Each item names the audit gap (G1 to G11), the consumer
that decides the shape, and a suggested trust boundary. Privileged interfaces
follow the existing pattern: bound only on the private shell connection
(`--private-desktop-session`), refused while the session is locked or a layer
owns keyboard focus, never exposed to compartment views
(`compartment_view_global`, `main.c:5083`).

## 1. Output management (G1) — first

Consumer: `libkscreen` (`kde_output_device_v2`, `kde_output_management_v2`).
Two options:

* **A. Implement the KDE protocols** in Carabiner. Pro: KScreen, `kscreen-doctor`,
  `kscreenctl` and the OSD work with no shell patch. Con: large surface (v2 device
  carries HDR, VRR, ICC, overscan, brightness) and it is KDE-private.
* **B. Add a small `mytop_output_control_v1` and a libkscreen backend** (patch 0010).
  Minimal event set: output name, make/model/serial or EDID hash, modes with
  refresh in mHz, current mode, position, scale, transform, enabled, priority;
  one `apply(config_serial)` request with a `succeeded`/`failed` result, and a
  `test` request. Reuse the persistence path that already exists
  (`output_config.c` and the `output-layout` and `primary-output` files) so a
  KScreen change survives a restart and the offline converter keeps working.

Recommend **B first** for the four-monitor milestone, keeping `kde_output_order_v1`
as is. Primary/priority writes go through the same file as
`lavender-display-layout`, so there is one source of truth. Mirroring is
rejected by the converter today; keep rejecting it in `apply`.

## 2. Global shortcuts (G2)

Consumer: every `KGlobalAccel` client, shortcut KCM, KRunner.
KWin hosts `KGlobalAccelD` as a library (audit: `kwin/src/globalshortcuts.cpp:97`).
Proposal: a tiny Qt helper `mytop-kglobalaccel` (patch 0011) instantiates
`KGlobalAccelD`, owns `org.kde.kglobalaccel` and listens on a private
`mytop_global_shortcuts_v1` interface. Carabiner sends each key press and release
with the modifier state *before* its own compositor bindings run on keys the helper has
claimed, and the helper answers "consumed" or not. The helper tells Carabiner
which key sequences are registered so it forwards only those (no keylogging of
the full stream). Carabiner's built-in accelerators (Super+Tab, Alt+F4,
Super+Escape) take precedence so a broken helper cannot lock the user out. Keys
are dropped while locked.

## 3. Form factor and profile (G3)

Consumers: `libkscreen` tablet mode, portal Settings, Lavender and Lilac layouts,
envmanager. Proposal: `mytop_form_factor_v1` with events `available(bool)`,
`engaged(bool)`, `docked(bool)`, `profile(name)` and a `set_profile(name)` request
(shell-only). Sources: libinput switch events (lid, tablet mode), external display
and keyboard attach. envmanager's `/Effects` and `/Scripting` calls become one
`set_profile` call; the profile selects window policy (maximise by default on
touch, floating on docked), edge gestures and the on-screen keyboard.

## 4. Window metadata (G4)

Consumer: overlay `mytopwindowtasksmodel.cpp`, pager, window list. wlr
foreign-toplevel gives title, app id, outputs and state. Add a Carabiner
extension `mytop_toplevel_extra_v1` (shell connection) with workspace membership,
geometry, stacking order, PID and a show-desktop state. Prefer extending
`ext_foreign_toplevel_list` ids so Windowcast and the shell share identity. Take
compartment labels from trusted launch provenance, never from client claims.

## 5. Lock, idle and ScreenSaver (G5)

Consumers: kscreenlocker's D-Bus API users (media players, `loginctl lock-session`).
A Mytop session helper owns `org.freedesktop.ScreenSaver` and `org.kde.screensaver`,
maps `Inhibit/UnInhibit` onto Carabiner's idle inhibit and `Lock` onto
`mytop_shell_lock_v1.lock`, and watches logind `Lock`/`Unlock` and `LockedHint`.
Auto-lock after idle uses ext-idle-notify from the helper. Authentication stays
in the locker (existing design).

## 6. Popup roles (G6)

Consumer: libplasma (`org_kde_plasma_surface`). Option 1: implement the protocol's
position, role, skip-taskbar and skip-switcher requests (small). Option 2: patch
libplasma to use layer-shell popups for tooltip/OSD/notification roles. Option 1
needs no shell patch and works with `popupplasmawindow.cpp` as is.

## 7–11 (short)

* **7 Screenshot / colour picker**: a trusted `mytop-screenshot` service reading
  `ext_image_copy_capture` with the same indicator rule as the portal; D-Bus
  façade for Spectacle and the portal.
* **8 On-screen keyboard**: evaluate `plasma-keyboard` (subtree imported) with
  `zwp_input_method_v2` / `text-input-v3` in Carabiner; replaces
  `org.kde.KWin.VirtualKeyboard` (`virtualkeyboard.cpp:13`).
* **9 Lilac edge gesture**: the switcher UI already exists in the Mobile overlay
  (layer-shell over `TasksModel`); only the trigger is missing. Carabiner sends touch
  edge-gesture events on the shell connection (`mytop_edge_gesture_v1`: begin,
  update, end with edge and progress), replacing `EffectTouchBorder`.
* **10 Night light / DPMS / blur**: `zwlr_output_power_management_v1` is the cheapest
  win (libkscreen DPMS needs `org_kde_kwin_dpms`, so a thin shim or libdpms patch);
  gamma control via `wlr_gamma_control_v1` for night light.
* **11 Input devices**: a D-Bus or Wayland interface listing libinput devices and
  their properties; start with touchpad and mouse for the KCMs.
