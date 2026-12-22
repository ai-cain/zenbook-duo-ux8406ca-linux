# Troubleshooting

## Hyprland reports configuration errors

```bash
hyprctl reload
hyprctl configerrors
```

If errors began after installation, uninstall the relevant component. The
first pre-install version of a replaced file is kept under
`${XDG_STATE_HOME:-~/.local/state}/ux8406ca-linux/backups/`.

## Displays are side by side

Confirm that `~/.config/hypr/monitors.lua` contains the two explicit rules and
that `hyprctl monitors` reports `eDP-1` at `0x0`, `eDP-2` at `0x900`, scale 2.
Check that another later-loaded monitor rule does not override them.

## Wrong panel changes brightness

Check command resolution and the candidate links:

```bash
type -a omarchy-brightness-display
find ~/.local/share/omarchy-backlights -maxdepth 2 -type l -ls
```

`~/.local/bin/omarchy-brightness-display` must resolve before the packaged
command. Also verify that both real devices still exist under
`/sys/class/backlight`; kernel naming can change.

Do not use `asus_screenpad` merely because it exists. Validate values and
physical effect before mapping any backlight.

## Keyboard Fn, brightness and backlight do nothing until it is re-plugged

Symptom: after boot the detachable keyboard's Fn shortcuts, brightness keys and
backlight do not work, but they start working after detaching and re-attaching
the keyboard.

Cause: the keyboard is enumerated before the graphical session starts. The
vendor-control HID node (USB interface 04) is then owned by `root:input`, and
the per-session `uaccess` ACL is not applied to it. A user who is not in the
`input` group cannot open it, so the listener cannot read the Fn reports or
send backlight and mode commands. Re-plugging works because the node is created
again while the session is active.

Check:

```bash
for n in /dev/hidraw*; do
  udevadm info -q property -n "$n" | grep -q 'ID_MODEL_ID=1bf2' || continue
  udevadm info -q property -n "$n" | grep -q 'ID_USB_INTERFACE_NUM=04' || continue
  ls -l "$n"; getfacl -p "$n"
done
id -nG
```

Fix: add your user to the `input` group, then log out and back in (or reboot).
The udev rule shipped in `configs/udev/70-ux8406ca-fn-mode.rules` already grants
this group access to that single interface.

```bash
sudo usermod -aG input "$USER"
```

Trade-off: `input` also grants read access to other input devices on the
machine. Skip this fix if that is not acceptable on a shared system, and
re-plug the keyboard after login instead.

Known limit: the listener runs inside the user session, so before login (for
example at the disk-unlock or login screen) the Fn shortcuts and brightness
keys stay inactive until you log in. The backlight is the exception: see
`docs/keyboard-backlight.md` ("Lit before login").

## Panel glitches that screenshots do not show

Symptom: visual corruption appears on a built-in panel, but a screenshot of the
same moment looks correct. The compositor output is fine, so the fault is
between the display engine and the panel.

Likely cause: Panel Self Refresh (PSR) on `i915`. Observed on kernel
`7.3.10-4-omarchy` with PSR2 on `eDP-1` and PSR1 on `eDP-2`; the glitch stopped
after disabling PSR at runtime. This is a short observation, not a confirmed
driver bug.

Test without rebooting (reverts on reboot):

```bash
sudo sh -c 'echo 1 > /sys/kernel/debug/dri/0000:00:02.0/i915_edp_psr_debug'
```

Make it permanent with Limine:

```bash
echo 'KERNEL_CMDLINE[default]+=" i915.enable_psr=0"' |
  sudo tee /etc/limine-entry-tool.d/ux8406ca-psr.conf
sudo limine-mkinitcpio
```

After rebooting, `grep -o 'i915.enable_psr=0' /proc/cmdline` must print the
option. Trade-off: the panels may use slightly more power. To undo it, delete
`/etc/limine-entry-tool.d/ux8406ca-psr.conf`, run `sudo limine-mkinitcpio` again
and reboot.

## Roll back

```bash
./uninstall.sh --all
hyprctl reload
hyprctl configerrors
```

Uninstall removes the managed PATH block and local symlink directories. For
files the installer replaced, it restores the first-install backup. It refuses
to overwrite a subsequently modified destination; resolve that conflict
manually so newer user work is not lost.
