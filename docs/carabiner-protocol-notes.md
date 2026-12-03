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

## 1. Output management (G1): proposal for the owner's decision

Consumer: `libkscreen`, and through it the KScreen KCM, `kscreen-doctor`,
`kscreenctl`, `kded_kscreen` and the OSD.

### What the consumer needs (read from source)

In 6.8.4 `libkscreen` has exactly one real backend, `WaylandBackend`, selected
in `src/backendmanager.cpp:57-62` (only `KSCREEN_BACKEND=Fake` changes it); there
is no plugin mechanism. It binds `kde_output_device_v2` (interface version 11) and
`kde_output_management_v2` (version 12) and gates every newer feature on the
version the compositor advertises (`waylandoutputdevice.cpp:367-490`). So a
compositor may advertise **low versions** and the stock backend still works.

Protocol XML to vendor (the repo already vendors `kde-output-order-v1.xml` under
`protocols/`; use the same pattern): `kde-output-device-v2.xml`,
`kde-output-management-v2.xml` from plasma-wayland-protocols, pinned to the same
revision as the Plasma 6.8.4 build. A copy exists at
`plasma-wayland-protocols 0.3.12` in the local cargo registry; the owner should
pin to the exact tag.

### Options

| | A. KDE protocols, low versions | B. wlr-output-management | C. New `mytop_output_control_v1` |
| --- | --- | --- | --- |
| Carabiner work | Write two globals by hand with `wl_resource`; wlroots has no helper for them. About 700 to 900 lines of C | `wlr_output_manager_v1` helper in wlroots, about 200 lines; not verified against the installed wlroots 0.19 headers here (header not found on this machine) | Small, but all new |
| Shell work | **None.** Stock `libkscreen`, `kscreen`, KCM work unchanged | New libkscreen backend (about 800 lines) and a patch to `backendmanager.cpp`; `libkscreen` is a separate Fedora package that the Workspace overlay does not rebuild, so a new overlay package is needed | New libkscreen backend, same cost as B |
| Feature gap | None for the milestone: priority is `set_priority` since version 3 | No priority, no EDID, no uuid; KScreen ordering needs a side channel | Whatever is designed |
| Tooling reuse | KScreen only | `wlr-randr`, `kanshi` too | none |
| Risk | KDE-private protocol could change in a later Plasma. Pinned to 6.8.4 it is stable | Mapping layer can drift from libkscreen | Same |

### Recommendation: A, phased, with the smallest viable subset

Reasons: it works on Bazzite with the unmodified distro KScreen packages, so the
owner can test arrangement on the four monitors before any shell RPM exists; it
adds no shell patch; and the protocol surface we must implement is small.

**Phase 1 (milestone).** Advertise `kde_output_device_v2` at version 3 and
`kde_output_management_v2` at version 3, to the **private shell connection only**
(the same gate as `ext_workspace` and foreign-toplevel; never to compartment views,
never while locked or while a layer owns keyboard focus).

Device events to send per output (baseline plus `name` and priority): `geometry`
(x, y, physical size, make, model, transform), `mode` and `current_mode` (with
`size`, `refresh` in mHz, `preferred` on the mode objects), `scale`, `enabled`,
`name`, `uuid`, `serial_number`, `eisa_id`, `edid` (may be empty), `capabilities`
(0), `overscan` (0), `vrr_policy` (0 or "never"), `rgb_range` (automatic), `done`.
`uuid`: a stable hash of make, model, serial and connector so a monitor keeps its
saved settings if it moves ports.

Management: `create_configuration`; configuration requests `enable`, `mode`,
`transform`, `position`, `scale`, `set_priority`, `apply`, `destroy`; events
`applied`, `failed`. Requests for features not advertised are ignored; refuse
mirroring (`set_replication_source`, not advertised) and custom modes.
`set_primary_output` is superseded by `set_priority` in the same interface;
accept version 3 only.

Semantics:
1. Validate the whole configuration first. Test each output with
   `wlr_output_test_state` before committing any; on any failure send `failed`
   and leave the live state alone. Same scale range as the file (1 to 4) and the
   same mode matching (exact, else nearest within 100 mHz).
2. Commit through the existing `commit_output_configuration` path
   (`main.c:894`) so lock, sleep veil, touch-output binding and indicator rules
   stay in one place; update `output_layout` positions and `output_order`.
3. Persist: write the applied result back to
   `${XDG_CONFIG_HOME:-~/.config}/mytop/output-layout` (and `priority=`), atomically
   (temp file, `fsync`, `rename`). Today `output_config.c` only parses the file;
   `save_settings` (line 171) updates memory. A writer is new code. Keep
   unknown lines and comments or move KScreen output to its own file read after
   `output-layout`, so a hand-edited file is never silently rewritten. The
   second choice is safer; it also needs one precedence rule: the last valid
   entry wins today (README), so the KScreen file simply loads last.
4. Publish new order through `kde_output_order_v1` as now. That protocol stays
   event-only; priority arrives through management.
5. Reject the whole config when the session is locked or sleeping (`failed`).

**Phase 2.** Raise versions for VRR, HDR, brightness and ICC once the DRM backend
supports them. Not needed for four monitors.

**`kded_kscreen`.** The daemon restores saved profiles at login and on hotplug.
For the first milestone, disable it in the Mytop session so there is one writer
(Carabiner), and revisit once Phase 1 is verified at runtime.

**What is not verified.** Whether the unmodified `kscreen` KCM behaves correctly
against a compositor that advertises version 3 was not tested (read from source
only). Whether `wlroots 0.19` on the build image exposes a usable helper for
option B was not checked on this machine.

**Open questions for the owner.**
1. Accept option A for the milestone, with B or C only if Phase 1 proves unsuitable?
2. Separate KScreen file loaded after `output-layout`, or rewrite `output-layout`?
3. Disable `kded_kscreen` in the Mytop session for now?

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
