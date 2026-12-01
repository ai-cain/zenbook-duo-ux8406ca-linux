-- BEGIN ux8406ca-linux noise-cancel-binding
-- Toggle the RNNoise noise-cancelling microphone, like ASUS AI Noise Cancelation.
o.bind("SUPER + ALT + N", "Noise cancel toggle", (os.getenv("HOME") or "") .. "/.local/bin/ux8406ca-noise-cancel toggle")
-- END ux8406ca-linux noise-cancel-binding
