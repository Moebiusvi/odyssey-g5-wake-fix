<p align="center">
  <img src="assets/icon.svg" width="96" height="96" alt="odyssey-g5-wake-fix logo">
</p>

<h1 align="center">odyssey-g5-wake-fix</h1>

<p align="center">
  Stop the Samsung Odyssey G5 from getting stuck in standby on Linux.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-Linux-lightgrey.svg" alt="Platform: Linux">
  <img src="https://img.shields.io/badge/KDE%20Plasma-6-1d99f3.svg" alt="KDE Plasma 6">
  <img src="https://img.shields.io/badge/shell-bash-4eaa25.svg" alt="Shell: Bash">
</p>

---

The **Samsung Odyssey G5 34" (LC34G55T / LC34G55TWWPXEN)** can fail to wake
from display sleep on Linux. The screen stays black and the only way to get it
back is to unplug the power cord. This repository explains why it happens and
ships a small script that prevents it.

## Contents

- [Quick start](#quick-start)
- [Symptoms](#symptoms)
- [Root cause](#root-cause)
- [What the script changes](#what-the-script-changes)
- [Recommended monitor settings](#recommended-monitor-settings)
- [Verifying the fix](#verifying-the-fix)
- [Compatibility](#compatibility)
- [Troubleshooting](#troubleshooting)
- [License](#license)

## Quick start

```sh
git clone https://github.com/Moebiusvi/odyssey-g5-wake-fix.git
cd odyssey-g5-wake-fix
./fix-samsung-g5.sh            # apply the fix (default)
```

Run it as your normal user, with the monitor switched on. Log out and back in
once afterwards so the new environment setting reaches every process.

| Command | Effect |
| --- | --- |
| `./fix-samsung-g5.sh` or `./fix-samsung-g5.sh apply` | Apply the fix |
| `./fix-samsung-g5.sh status` | Show the current DDC/CI state |
| `./fix-samsung-g5.sh revert` | Undo everything |

## Symptoms

- After the screen locks and the displays turn off, the G5 never comes back.
- The monitor ignores the power button until the power cord is pulled.
- The session log shows
  `DDCutilDisplay: "LC34G55T" failed to set DDC/CI brightness`.
- `kscreen-doctor -o` or your display settings list a placeholder display
  (`NVD 0 0 0 0 0`, 640×480) on the G5's port.

## Root cause

Observed on KDE Plasma 6 (Wayland) with an NVIDIA RTX 3070 over DisplayPort:

1. The screen locks and KDE turns the displays off (DPMS).
2. About a minute later the G5 enters its own standby and drops off the
   DisplayPort link, sending a hotplug event.
3. On wake, KDE sends **DDC/CI** brightness commands to the monitor, which does
   not answer them.
4. The monitor's controller is now hung. It stops answering even EDID reads,
   so the GPU driver falls back to a placeholder display. Only removing power
   resets the controller.

The fix is to stop sending DDC/CI traffic to the monitor at all.

## What the script changes

| Component | Change | Where it is stored |
| --- | --- | --- |
| KWin | Sets the G5's output to **DDC/CI: disallowed**, so KWin no longer sends brightness or dimming commands to it. Also resets KWin's brightness for the G5 to 100% (see note below). | `~/.config/kwinoutputconfig.json` |
| PowerDevil | Sets `POWERDEVIL_NO_DDCUTIL=1`, so PowerDevil stops probing monitors with ddcutil. Restarts PowerDevil if it is running. | `~/.config/environment.d/90-samsung-g5-no-ddc.conf` |

> [!NOTE]
> Without DDC/CI, KWin switches to software dimming and keeps the old
> brightness percentage, which would darken the picture. The script resets it
> to 100% so only the monitor's own backlight setting applies.

**Trade-off:** the Plasma brightness slider no longer changes the G5's hardware
backlight. Adjust brightness from the monitor's on-screen menu instead.

The script finds the G5 by the model name in its EDID, so it works whatever
port the monitor is connected to.

## Recommended monitor settings

Change these in the G5's on-screen menu (the joystick under the bottom bezel):

- **System → Auto Source Switch+ → Off.** When it is on, the monitor scans its
  inputs and then drops into a deeper standby, which makes waking unreliable.
- **Eco Saving Plus → Off** and **Off Timer → Off.**
- Keep the firmware up to date. Updates are on Samsung's support page for your
  model and install from a USB stick.

## Verifying the fix

```sh
./fix-samsung-g5.sh status
kscreen-doctor --dpms off   # wait ~2 minutes, until the LED shows standby
```

Then press a key or move the mouse. The monitor should wake normally.

## Compatibility

| Environment | Status |
| --- | --- |
| KDE Plasma 6, Wayland, NVIDIA, DisplayPort | Tested |
| Other Plasma 6 setups (X11, AMD, Intel, HDMI) | Expected to work, untested |
| GNOME and other desktops | Nothing to do by default (see below) |

GNOME and most other desktops don't send DDC/CI on their own. If you installed
a DDC brightness extension or a ddcutil-based service, disable it for this
monitor.

**Other G5 sizes.** Only the 34" LC34G55T is tested. If another model has the
same problem, pass its EDID model name:

```sh
G5_EDID_NAME=LC27G55T ./fix-samsung-g5.sh
```

## Troubleshooting

**"Samsung G5 not detected right now".** The monitor was asleep or unplugged
when the script ran, so the KWin setting was skipped. Turn it on and run the
script again.

**"kscreen-doctor could not change the DDC/CI setting".** Your Plasma version
is too old to have the per-output DDC/CI option. Update Plasma, or rely on the
PowerDevil part of the fix alone.

**The monitor still gets stuck.** Run `./fix-samsung-g5.sh status` and confirm
that both lines show DDC/CI as disallowed or disabled. Then check for other
tools that use ddcutil, such as brightness widgets or `ddcutil` cron jobs.

## License

Released under the [MIT License](LICENSE).
