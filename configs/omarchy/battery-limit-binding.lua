-- BEGIN ux8406ca-linux battery-limit-binding
-- Switch the battery charge limit between protected 80% and full 100%.
o.bind("SUPER + ALT + B", "Battery limit toggle", (os.getenv("HOME") or "") .. "/.local/bin/ux8406ca-battery-limit toggle")
-- END ux8406ca-linux battery-limit-binding
