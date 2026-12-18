<img src="assets/icon.svg" width="64" height="64" alt="">

# samsungg5linux

Fix for the **Samsung Odyssey G5 34" (LC34G55T / LC34G55TWWPXEN)** not waking
from display sleep on Linux. You'd have to unplug the power cord to get it back.

## What goes wrong

Seen on KDE Plasma 6 (Wayland) with an NVIDIA RTX 3070 over DisplayPort:

1. The screen locks and KDE turns the displays off (DPMS).
2. About a minute later the G5 goes into standby and drops off the DP link
   (it sends a hotplug event).
3. On wake, KDE sends **DDC/CI** brightness commands to the monitor.
   The monitor doesn't answer (`DDCutilDisplay: "LC34G55T" failed to set DDC/CI brightness`).
4. The monitor's controller is now hung. It stops answering even EDID reads,
   so the NVIDIA driver shows a placeholder `NVD 0 0 0 0 0` 640×480 display on DP-2.
   Only removing power resets it.

## Fix

Stop all DDC/CI traffic to the monitor:

```sh
./fix-samsung-g5.sh          # apply
./fix-samsung-g5.sh status
./fix-samsung-g5.sh revert
```

This does two things:

- `kscreen-doctor output.DP-2.ddcCi.disallow`: KWin stops sending brightness and
  dimming commands to the G5. The setting is saved in `~/.config/kwinoutputconfig.json`.
  The script also sets KWin's brightness for the G5 back to 100%. Without that,
  KWin switches to software dimming and keeps the old percentage, which darkens the picture.
- `~/.config/environment.d/90-samsung-g5-no-ddc.conf` sets `POWERDEVIL_NO_DDCUTIL=1`,
  so PowerDevil stops probing and controlling monitors over ddcutil.

What changes for you: the Plasma brightness slider no longer changes the G5's
hardware backlight. Set the brightness from the monitor's own menu instead.

On GNOME and others nothing sends DDC/CI by default. If you installed a DDC
brightness extension or a ddcutil-based service, disable it for this monitor.

## Also recommended: monitor menu settings

Change these in the G5's on-screen menu (joystick under the bottom bezel):

- **System → Auto Source Switch+ → Off.** With it on, the monitor scans its
  inputs and then falls into a deeper standby, which makes waking unreliable.
- **Eco Saving Plus → Off**, and **Off Timer → Off**.
- Keep the monitor firmware up to date from Samsung's support page for your model
  (the update installs from a USB stick).

## Testing

```sh
kscreen-doctor --dpms off   # then wait ~2 minutes (until the monitor's LED shows standby)
# press a key / move the mouse
```

## License

MIT. See [LICENSE](LICENSE).
