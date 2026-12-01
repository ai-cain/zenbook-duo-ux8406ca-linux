# Battery charge limit

Problem: Linux charges the battery to 100% by default. MyASUS on Windows offers
"Battery Health Charging" to stop earlier and extend battery lifespan.

Cause: The kernel `asus-wmi` driver already exposes the firmware threshold at
`/sys/class/power_supply/BAT0/charge_control_end_threshold`, but nothing sets
it, and the firmware does not keep the value across boots.

Workaround: `--battery-limit` installs a udev rule that reapplies the saved
limit whenever `BAT0` appears, and the `ux8406ca-battery-limit` command:

| Limit | MyASUS name |
|---|---|
| `60` | Maximum lifespan |
| `80` (default) | Balanced |
| `100` | Full capacity |

```bash
./install.sh --battery-limit
ux8406ca-battery-limit status
ux8406ca-battery-limit 100   # before a trip, charge to full
ux8406ca-battery-limit 80    # back to protection
ux8406ca-battery-limit toggle
```

`Super + Alt + B` switches between 80% and 100% and shows the limit in the
OSD. From a shortcut there is no terminal for a password, so it uses
passwordless `sudo` when allowed and `pkexec` otherwise.

Changing the limit needs `sudo`: it writes `/etc/ux8406ca-battery-limit` and the
sysfs threshold.

How to revert:

```bash
./uninstall.sh --battery-limit
```

This removes the rule and the saved value, and restores 100% charging.
