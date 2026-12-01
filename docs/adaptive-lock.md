# Adaptive Lock

Problem: MyASUS on Windows locks the laptop when the user walks away. The
UX8406CA has no human-presence sensor (only an ambient-light sensor, the
accelerometer and the hinge sensor), so Linux has nothing equivalent.

Workaround: `--adaptive-lock` installs `ux8406ca-adaptive-lock`. `swayidle`
watches for input idle time. After 30 seconds without keyboard or mouse input,
and again at 90 seconds, it opens the webcam for about 1.5 seconds, looks for a
face with OpenCV's frontal-face Haar cascade and closes the camera. No frame is
saved. With no face, it runs `omarchy-system-lock` instead of waiting for
Omarchy's own lock timeout.

| Shortcut | Action |
|---|---|
| `Super + Alt + A` | Turn Adaptive Lock on/off (OSD shows the state) |

It is installed **off**. Commands:

```bash
ux8406ca-adaptive-lock on|off|toggle|status
ux8406ca-adaptive-lock test     # one camera check: face=yes|no
```

Dependencies (official Arch repositories):

```bash
sudo pacman -S swayidle python-opencv
./install.sh --adaptive-lock
```

Tradeoffs:

- The camera LED turns on briefly at each idle check, including while you read
  without touching anything.
- If the camera is busy (a video call) or missing, it never locks.
- A face turned away or poor lighting can be missed; the check then locks.
  Any input unlocks through the normal Omarchy lock screen.

Tunable through environment variables: `UX8406CA_ADAPTIVE_LOCK_IDLE`
(seconds, default 30) and `UX8406CA_ADAPTIVE_LOCK_CAMERA` (default
`/dev/video0`).

How to revert:

```bash
./uninstall.sh --adaptive-lock
```
