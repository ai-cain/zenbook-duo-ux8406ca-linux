-- BEGIN ux8406ca-linux adaptive-lock-binding
-- Toggle Adaptive Lock (lock when no face is seen after 30 s idle).
o.bind("SUPER + ALT + A", "Adaptive lock toggle", (os.getenv("HOME") or "") .. "/.local/bin/ux8406ca-adaptive-lock toggle")
-- END ux8406ca-linux adaptive-lock-binding
