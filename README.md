# hypr-autoscroll

Windows-style middle-click autoscrolling for Hyprland.

This is a fork of [estebanhiram/hypr-autoscroll](https://github.com/estebanhiram/hypr-autoscroll)
that adds live tuning and startup controls. The original plugin and engine are
Esteban's work — see [Credits](#credits).

<p align="center">
  <img src="preview.png" alt="The Hypr Autoscroll bar widget with its tuning panel open" width="360">
</p>

**On Omarchy?** The bar widget is the Omarchy-specific part. Install the
widget, then run the [setup script](#automatic-omarchy-quattro-setup) once to
build and load the engine; until then the icon shows as unavailable. On other
distributions, install the Hyprland plugin directly; the widget is not
involved.

## Which install do I need?

The autoscroll engine is a normal Hyprland plugin and works on any distribution
that can build Hyprland plugins. Only the bar widget requires Omarchy Quattro.

| Setup | Guide |
| --- | --- |
| Omarchy Quattro, engine and bar widget | [Automatic Omarchy setup](#automatic-omarchy-quattro-setup) |
| Hyprland on another distribution, engine only | [Manual hyprpm setup](#manual-hyprpm-setup) |
| No `hyprpm` or custom headers | [Manual installation](#manual-installation) |

Enable middle-button autoscroll mode, middle-click a scrollable surface, then
move the pointer away from the activation point. Direction controls the scroll
direction and distance controls the speed.

The plugin sends native Wayland continuous-axis events from inside Hyprland. It
does not require root access, `/dev/input`, `uinput`, or a background input
daemon.

> [!WARNING]
> Hyprland plugins run inside the compositor and are ABI-sensitive. Install
> with `hyprpm` so the plugin is built against your Hyprland version. Do not
> copy a prebuilt `.so` from another system.

If you'd like to support the original author:
https://donate.stripe.com/aFa6oIgw87pIbtk7FVe3e03

## Features

- Native Omarchy Quattro bar widget with an on/off switch, sensitivity and
  acceleration sliders, a startup-mode choice and theme-colored icon
- Smooth vertical and horizontal autoscrolling
- Fixed scroll target while the pointer moves
- Native `all-scroll` cursor while scrolling
- Shortcut-controlled middle-button mode 
- Normal middle-button behavior when the mode is disabled
- Automatic exit on another click or physical wheel input
- Pointer-constrained applications such as games are ignored
- Lua and legacy Hyprland configuration support

## Requirements

- Hyprland with plugin support
- `hyprpm` for the recommended managed installation
- Omarchy Quattro (version 4 or newer) for the automatic Omarchy setup
- A C++23 compiler, Make, and Hyprland headers for manual installation

Since Hyprland 0.56, Arch-based distributions (including Omarchy) ship `hyprpm`
as a package separate from `hyprland`. Install it with `omarchy pkg add hyprpm`
or `sudo pacman -S hyprpm`; without it, the plugin cannot load and Hyprland
reports its configuration keys as unknown.

Omarchy 4.6.0 with Hyprland 0.57.2 is currently verified, along with Omarchy
4.0.2 with Hyprland 0.56.2 and standalone Hyprland 0.55.2 and 0.56.0. Other Hyprland releases may require a matching
plugin revision because Hyprland does not guarantee plugin ABI compatibility.

## Install with hyprpm

### Automatic Omarchy Quattro setup

Omarchy Quattro users can install the plugin, configure startup loading,
register an Omarchy-native shortcut, and add the bar widget from a checkout:

```bash
git clone https://github.com/Xnn82/hypr-autoscroll
cd hypr-autoscroll
./scripts/setup-omarchy.sh
```

Or as one line:

```bash
git clone --depth 1 https://github.com/Xnn82/hypr-autoscroll \
  && ./hypr-autoscroll/scripts/setup-omarchy.sh
```

The default shortcut is `SUPER + SHIFT + middle click` (`SUPER + SHIFT + mouse:274`
in Hyprland terms). A notification shows the shortcut when setup finishes.
Choose another combination during setup:

```bash
./scripts/setup-omarchy.sh --shortcut "SUPER + ALT + A"
```

If you installed the bar widget through Omarchy's plugin command, the same
script is already in the plugin folder:

```bash
~/.config/omarchy/plugins/io.github.xnn82.hypr-autoscroll/scripts/setup-omarchy.sh
```

The script verifies that Omarchy Quattro is installed, keeps Hyprland changes
under `~/.config/hypr/`, and installs the shell widget through Omarchy's plugin
commands. It creates backups before changing existing files, refuses
conflicting shortcuts or unmanaged configuration, and updates an existing
hyprpm installation when run again.

Setup installs the hyprpm plugin from the repository this checkout came from,
pinned to that checkout's full commit SHA, so a fork builds its own engine and
the build matches the code you reviewed. If a verified revision cannot be
determined, setup stops and asks you to run it from a git checkout or pass
`HYPR_AUTOSCROLL_REV=<full-commit-sha>` (and `HYPR_AUTOSCROLL_REPOSITORY=<git-url>`
when installing from another repository). Running it over an upstream install
replaces that repository instead of updating it.

Running setup again keeps your existing shortcut and settings. Pass
`--fresh-settings` to move the old files aside as `*.old` first and start over
with defaults (nothing is lost, so you can copy old values back). If your
install still uses the old `SUPER + A` default, setup moves it to the new
default because `SUPER + A` clashes with Omarchy's own "Select all" binding.
Review [`setup-omarchy.sh`](scripts/setup-omarchy.sh) before running it if
desired.

#### After Omarchy updates

`omarchy update` does not rebuild hyprpm plugins. When it updates Hyprland, the
plugin stays unloaded until you rebuild it. Re-run the setup script from your
checkout (it rebuilds the pinned revision and asks for `sudo` when needed):

```bash
./scripts/setup-omarchy.sh
```

If you no longer have the checkout, clone the repository again and run the same
command from it.

At login, the setup's startup hook checks that the plugin actually loaded. If
it did not, a notification says why; click it (or its "Rebuild now" button) to
open a terminal that runs setup for you. Installs set up before this check
existed get it the next time setup runs.

#### Quattro bar widget

The mouse icon is placed near the other system controls on the right side of
the bar:

- Left-click opens the popup. Use its switch to enable or disable
  middle-button autoscroll mode.
- Drag the sensitivity slider from `0.5×` to `6×`; the setting persists across
  logins. Higher values can still be set with `hyprctl`.
- Drag the acceleration slider from `0.1` to `3` to set how quickly speed
  builds up; `hyprctl` still accepts up to `8`. The dead zone stays
  configurable with `hyprctl hypr-autoscroll dead-zone` or the `dead_zone` key
  in `~/.config/hypr/autoscroll-tuning`.
- Choose **On**, **Off**, or **Last** under **Startup Default** to control
  whether middle-button mode is enabled at login, disabled, or restored from
  your last session.
- Turn **Theme-colored icon** on to use the bar foreground when autoscroll is
  active, or off to use the original red accent. It is on by default.
- Right-click or middle-click toggles the mode immediately.
- Scroll over the bar icon to adjust sensitivity in `0.25×` steps.

The icon is dim while normal middle-click behavior is active and highlighted
while autoscroll mode is enabled. The popup and shortcut stay synchronized.

To remove it later, see [Uninstall](#uninstall).

### Manual hyprpm setup

Pin the commit you intend to build (replace `<full-commit-sha>` with a full
40-character SHA from this repository):

```bash
hyprpm add https://github.com/Xnn82/hypr-autoscroll <full-commit-sha>
hyprpm enable hypr-autoscroll
hyprpm reload
```

On Omarchy Quattro, install the shell widget separately after loading the
Hyprland plugin:

```bash
omarchy plugin add https://github.com/Xnn82/hypr-autoscroll --yes
omarchy bar put io.github.xnn82.hypr-autoscroll --before omarchy.power
```

To load enabled plugins when Hyprland starts, add the following to your Lua
autostart configuration:

```lua
hl.on("hyprland.start", function()
  hl.exec_cmd("hyprpm reload")
end)
```

For legacy configuration:

```ini
exec-once = hyprpm reload
```

## Manual installation

Use this method if `hyprpm` cannot update its cached Hyprland headers. It builds
the plugin against the headers installed by your distribution.

On Arch Linux and Omarchy:

```bash
sudo pacman -S --needed base-devel git hyprland
git clone https://github.com/Xnn82/hypr-autoscroll \
  "$HOME/.local/src/hypr-autoscroll"
make -C "$HOME/.local/src/hypr-autoscroll" clean all test
hyprctl plugin load \
  "$HOME/.local/src/hypr-autoscroll/build/hypr-autoscroll.so"
```

The path passed to Hyprland must be absolute. To load the plugin automatically
with a Lua configuration, place this before the plugin settings:

```lua
hl.plugin.load(
  os.getenv("HOME") .. "/.local/src/hypr-autoscroll/build/hypr-autoscroll.so"
)
```

For a legacy configuration, use your actual absolute path:

```ini
plugin = /home/your-user/.local/src/hypr-autoscroll/build/hypr-autoscroll.so
```

After a Hyprland update, rebuild the plugin before loading it again:

```bash
git -C "$HOME/.local/src/hypr-autoscroll" pull --ff-only
make -C "$HOME/.local/src/hypr-autoscroll" clean all test
```

## Recommended setup

Installing the plugin does not create a shortcut automatically. The shortcut
is a normal Hyprland binding, so you can use any free key combination.

The recommended setup keeps the middle button normal by default. Change
`autoscroll_shortcut` below to choose the toggle shortcut:

```lua
local autoscroll_shortcut = "SUPER + SHIFT + mouse:274" -- middle click

hl.config({
  plugin = {
    hypr_autoscroll = {
      direct_activation = false,
    },
  },
})

hl.bind(autoscroll_shortcut, hl.dsp.exec_cmd("hyprctl hypr-autoscroll toggle"), {
  description = "Toggle middle-button autoscroll",
})
```

Usage:

1. Press `SUPER + SHIFT` and middle-click to enable middle-button autoscroll mode.
2. Middle-click a scrollable window.
3. Move away from the activation point to scroll.
4. Click or use the physical wheel to end the current scroll session.
5. Press `SUPER + SHIFT` and middle-click again to restore normal middle-button
   behavior.

Hyprland displays a notification when the middle-button mode changes. Middle
clicks made while holding `SUPER`, `CTRL`, `ALT` or `SHIFT` never start a
scroll, so they reach your shortcuts and applications as usual.

### Omarchy

Put the `hl.config` block in `~/.config/hypr/hyprland.lua`. Put this
Omarchy-native binding in `~/.config/hypr/bindings.lua`:

```lua
local autoscroll_shortcut = "SUPER + SHIFT + mouse:274" -- Change this to any free combination.

o.bind(autoscroll_shortcut, "Toggle middle-button autoscroll", "hyprctl hypr-autoscroll toggle")
```

The description makes the shortcut appear in Omarchy's keybindings menu. Keep
customizations under `~/.config/hypr/`; files under `/usr/share/omarchy/` are
managed by Omarchy and must not be edited directly.

### Legacy Hyprland configuration

Choose the modifiers and key in the `bindd` line. Hyprland 0.57 removed plugin
dispatchers, so on 0.57 and newer use
`exec, hyprctl hypr-autoscroll toggle` instead of the dispatcher:

```ini
bindd = SUPER SHIFT, mouse:274, Toggle middle-button autoscroll, hypr-autoscroll:middle-mode, toggle
```

## Uninstall

First remove the `hypr_autoscroll` configuration and shortcut binding that you
added during setup.

If installed with `hyprpm`:

```bash
hyprpm disable hypr-autoscroll
hyprpm remove hypr-autoscroll
hyprpm reload
```

If the Quattro widget was installed manually, remove it with:

```bash
omarchy plugin remove io.github.xnn82.hypr-autoscroll --yes
```

Keep your startup `hyprpm reload` command if you use other Hyprland plugins.

If loaded from a manual build, also remove its `hl.plugin.load(...)` or legacy
`plugin = ...` line. Unload the running plugin using the same absolute path
that was used to load it:

```bash
hyprctl plugin unload /absolute/path/to/build/hypr-autoscroll.so
```

Run `make clean` inside the cloned repository to remove the compiled plugin.
The source directory can then be deleted if it is no longer needed.

## Configuration

```lua
hl.config({
  plugin = {
    hypr_autoscroll = {
      enabled = true,
      direct_activation = false,
      button = 274,
      dead_zone = 12.0,
      sensitivity = 4.0,
      acceleration = 1.075,
      max_speed = 1500.0,
      horizontal = true,
      vertical = true,
      frame_interval_ms = 16,
    },
  },
})
```

| Option | Default | Description |
| --- | ---: | --- |
| `enabled` | `true` | Enables the plugin |
| `direct_activation` | `true` | Starts with middle-button autoscroll mode enabled |
| `button` | `274` | Linux input button code; `274` is `BTN_MIDDLE` |
| `dead_zone` | `12.0` | Pointer distance before scrolling starts |
| `sensitivity` | `4.0` | Scroll velocity multiplier |
| `acceleration` | `1.075` | Speed curve exponent; `1.0` is linear |
| `max_speed` | `1500.0` | Maximum scroll velocity |
| `horizontal` | `true` | Enables horizontal scrolling |
| `vertical` | `true` | Enables vertical scrolling |
| `frame_interval_ms` | `16` | Delay between generated scroll frames |

Legacy configuration uses the same option names:

```ini
plugin {
    hypr_autoscroll {
        enabled = true
        direct_activation = false
        sensitivity = 4
    }
}

bind = SUPER SHIFT, mouse:274, hypr-autoscroll:middle-mode, toggle
```

## Commands

### Status and Quattro controls

The plugin registers a `hyprctl` command used by the Quattro widget. Query its
current state as JSON:

```bash
hyprctl -j hypr-autoscroll
```

Toggle middle-button mode or update the live tuning values:

```bash
hyprctl hypr-autoscroll toggle
hyprctl hypr-autoscroll sensitivity 5.25
hyprctl hypr-autoscroll dead-zone 20
hyprctl hypr-autoscroll acceleration 0.8
```

The JSON status includes the current `deadZone` and `acceleration` and a
`limits` object with the accepted ranges, so a widget can build sliders
without hard-coding them. Sensitivity changes made through the Quattro widget
are saved to `~/.config/hypr/autoscroll-sensitivity`; dead zone, acceleration,
the startup choice, and the panel's `theme_icon` preference are saved to
`~/.config/hypr/autoscroll-tuning`. The engine values are restored at login.

### Middle-button mode

The Lua function accepts `toggle`, `on`, `off`, and `status`, and returns the
resulting mode state:

```lua
hl.plugin.hypr_autoscroll.middle_mode("toggle")
```

Legacy dispatcher (Hyprland 0.56 and older; on 0.57 and newer use
`hyprctl hypr-autoscroll toggle`):

```ini
hypr-autoscroll:middle-mode, toggle
```

### Current scroll session

The separate session command starts or stops autoscrolling immediately at the
current pointer:

```lua
hl.plugin.hypr_autoscroll.toggle("toggle")
```

Legacy dispatcher (Hyprland 0.56 and older):

```ini
hypr-autoscroll:toggle, toggle
```

Both commands accept `toggle`, `on`, and `off`.

## Build from source

On Arch Linux:

```bash
sudo pacman -S --needed base-devel hyprland
make
make test
```

The plugin is written to `build/hypr-autoscroll.so`.

Load a local build:

```bash
hyprctl plugin load "$(pwd)/build/hypr-autoscroll.so"
```

Unload it:

```bash
hyprctl plugin unload "$(pwd)/build/hypr-autoscroll.so"
```

CMake is also supported:

```bash
cmake -S . -B build-cmake -DBUILD_TESTING=ON
cmake --build build-cmake
ctest --test-dir build-cmake --output-on-failure
```

## Behavior and limitations

- Autoscroll is refused when the session is locked, no pointer-focused surface
  exists, or a client has constrained the pointer.
- Pointer motion is withheld from clients during a scroll session so scrolling
  remains attached to the original surface.
- A non-activation click restores normal pointer focus before the click is
  passed through.
- There is not yet a fixed visual marker at the activation point.
- Applications can interpret continuous-axis values differently, so tuning
  may vary slightly between toolkits.

## Troubleshooting

If a "Hypr Autoscroll needs a rebuild" notification appears at login, Hyprland
was updated and the plugin must be rebuilt for it. Click the notification, or
run `hyprpm update && hyprpm reload` in a terminal; it asks for your password
to install the new Hyprland headers.

If plugin loading suddenly stopped working after a system update, check that
`hyprpm` is still installed. Recent Hyprland packages on Arch-based systems no
longer bundle it:

```bash
command -v hyprpm || omarchy pkg add hyprpm
```

If `hyprpm add` reports that its headers are outdated, refresh its cache and
retry with the commit you intend to build:

```bash
hyprpm update
hyprpm add https://github.com/Xnn82/hypr-autoscroll <full-commit-sha>
```

If Hyprland shows `[hypr-autoscroll] Hyprland/header version mismatch`, or
reports `plugin.hypr_autoscroll` keys as unknown right after an update, hyprpm
built the plugin with stale headers. This happens when a distribution rebuilds
the same Hyprland release against newer libraries: hyprpm only compares the
Hyprland commit, so it keeps its old headers. Force a refresh:

```bash
hyprpm update -f
```

The Omarchy setup script detects this by comparing `hyprctl version -j`'s
`abiHash` with hyprpm's cached headers, and runs the refresh for you.

If `hyprpm update` fails or the error remains, use the manual installation
method above. `hyprpm purge-cache` is also available, but it removes the cache
and build state for every `hyprpm` plugin.

After updating Hyprland, rebuild a manual installation or update managed
plugins:

```bash
hyprpm update -f
hyprpm reload
```

If you manage the plugin with hyprpm yourself (not the setup script), rebuild a
pinned revision with `hyprpm add https://github.com/Xnn82/hypr-autoscroll <full-commit-sha>`
after removing the old one.

List loaded plugins:

```bash
hyprctl plugin list
```

Check configuration errors:

```bash
hyprctl configerrors
```

If Hyprland rejects a manually built plugin, clean and rebuild it against the
currently installed headers:

```bash
make clean
make
```

## Contributing

Bug reports and pull requests are welcome. When reporting a problem, include:

- Hyprland version
- Application and toolkit, if known
- Relevant plugin configuration
- Steps that reproduce the behavior

Please run both build paths and the tests before submitting changes.

## Credits

This project is a fork of
[hypr-autoscroll](https://github.com/estebanhiram/hypr-autoscroll) by
[Esteban (@estebanhiram)](https://github.com/estebanhiram). The autoscroll
engine, the original Omarchy integration, and the 0.5.0 feature set are his
work. Thank you for building it and sharing it under the BSD 3-Clause license.

The 0.6.0 tuning panel, startup controls, settings persistence, tests, and
documentation in this fork were added by **Big Pickle**, an AI coding agent
running in [OpenCode](https://opencode.ai), working with
[Xnn (@Xnn82)](https://github.com/Xnn82), who maintains this fork.

The donation link above goes to the original author. If this fork is useful to
you, please consider supporting him first.

## License

BSD 3-Clause. See [LICENSE](LICENSE).
