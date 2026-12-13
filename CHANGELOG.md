# Changelog

## 0.6.0 — 2026-12-12

### Added

- **Acceleration slider and a 0.5–6× sensitivity range in the bar widget.**
  The popup exposes acceleration from `0.1` to `3` (the engine still accepts
  up to `8` through `hyprctl`) alongside sensitivity, and reads their accepted
  ranges from the running plugin. Acceleration is saved to
  `~/.config/hypr/autoscroll-tuning` and sensitivity to
  `~/.config/hypr/autoscroll-sensitivity`. Dead zone remains available through
  `hyprctl hypr-autoscroll dead-zone` and the tuning file.
- **Optional theme-colored icon.** Turn **Theme-colored icon** on to use the
  bar foreground when autoscroll is active, or off to use the theme accent.
  It is on by default and remembered across restarts.
- **Startup Default choice.** Pick **On**, **Off**, or **Last** to decide
  whether middle-button mode is enabled at login, disabled, or restored from
  the last session. The toggle shortcut and the bar widget record the mode as
  it changes.
- **Settings survive reinstall.** Running `setup-omarchy.sh` again keeps the
  existing shortcut, sensitivity, tuning, startup choice, and icon preference.
  Pass `--fresh-settings` to move them aside as `*.old` and start over.
- `hyprctl hypr-autoscroll dead-zone <value>` and
  `hyprctl hypr-autoscroll acceleration <value>`; the JSON status now reports
  the live values and their limits.

### Changed

- The acceleration option now accepts `0.1`–`8.0` instead of `0.5`–`3.0`.
- The generated shortcut and startup hook keep the last middle-button mode in
  sync, so the **Last** startup choice is accurate.
- The bar icon sizes itself for vertical bars, so the widget works on left and
  right bar positions as well as top and bottom.
- The README opens with a preview of the tuning panel.

### Credits

- This release is a fork of
  [estebanhiram/hypr-autoscroll](https://github.com/estebanhiram/hypr-autoscroll).
  Thank you to Esteban for the original plugin, autoscroll engine, and Omarchy
  integration.
- The tuning panel, startup controls, settings persistence, tests, and
  documentation were added by **Big Pickle**, an AI coding agent running in
  [OpenCode](https://opencode.ai), working with
  [Xnn (@Xnn82)](https://github.com/Xnn82).

## 0.5.0 — 2026-12-04

### Fixed

- **Works with Hyprland 0.57 (Omarchy 4.6).** Hyprland 0.57 changed the plugin
  API, so the plugin no longer built and Omarchy reported errors after
  updating. It now builds and loads on 0.57 and still supports 0.55 and 0.56.
  To pick up the fix, run `hyprpm update && hyprpm reload`, or run the Omarchy
  setup again.

### Added

- **Rebuild prompt at login.** `omarchy update` does not rebuild hyprpm
  plugins, so a Hyprland update leaves autoscroll unloaded. At login, the setup
  now checks that the plugin actually loaded. If it did not, a notification
  says why; click it (or **Rebuild now**) to open a terminal that runs
  `hyprpm update && hyprpm reload` and asks for your password. If hyprpm is
  missing, it installs it first. Run the setup again to get this check on an
  existing install.

### Changed

- Hypr Autoscroll notifications now show the same mouse icon as the bar
  widget, in your theme's colors.
- The legacy `hypr-autoscroll:toggle` and `hypr-autoscroll:middle-mode`
  dispatchers are unavailable on Hyprland 0.57 and newer, which removed plugin
  dispatchers. Use `hyprctl hypr-autoscroll toggle` or the Lua functions
  instead; Omarchy setups already do.
