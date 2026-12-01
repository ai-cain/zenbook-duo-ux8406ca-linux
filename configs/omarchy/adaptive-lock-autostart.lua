-- BEGIN ux8406ca-linux adaptive-lock
-- Watch for idle time and check the camera for a face (only when enabled).
o.launch_on_start((os.getenv("HOME") or "") .. "/.local/bin/ux8406ca-adaptive-lock --watch")
-- END ux8406ca-linux adaptive-lock
