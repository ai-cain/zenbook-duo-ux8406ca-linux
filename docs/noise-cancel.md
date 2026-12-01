# Noise-cancelling microphone

Problem: Windows offers ASUS "AI Noise Cancelation" for the microphone; Linux
has no equivalent enabled by default.

Workaround: `--noise-cancel` installs a PipeWire filter-chain that runs the
microphone through RNNoise (a small neural network, low CPU use) and exposes
it as a virtual source named **Noise Cancelling Mic**, which becomes the
default microphone. Meet, Discord and other apps use it without changes.

Dependency (official Arch repositories):

```bash
sudo pacman -S noise-suppression-for-voice
./install.sh --noise-cancel
```

Config: `configs/pipewire/99-noise-cancel-mic.conf`, installed to
`~/.config/pipewire/pipewire.conf.d/`. Raise `VAD Threshold (%)` to cut more
background noise, lower it if quiet speech is clipped.

`Super + Alt + N` switches between the filtered and the raw microphone and
shows the state in the OSD (`ux8406ca-noise-cancel on|off|toggle|status`).

Note: installing and uninstalling restart PipeWire. Apps that were already
playing audio, such as a browser tab, lose their stream and must be reloaded.

How to revert:

```bash
./uninstall.sh --noise-cancel
```
