# sunshine

Game and desktop streaming host ([Sunshine](https://docs.lizardbyte.dev/projects/sunshine/latest/)) for [Moonlight](https://moonlight-stream.org/) clients on Wayland.

`default.nix` enables `services.sunshine` with:

- `capSysAdmin` for Wayland DRM/KMS capture
- `uinput` + `uinput`/`input` groups for virtual mouse, keyboard, and gamepad input
- Firewall ports (TCP `47984`, `47989`, `47990`, `48010`; UDP `47998`–`48000`, `48002`, `48010`)
- Avahi discovery on the local network
- Autostart with `graphical-session.target`

`settings` and `applications` can be managed declaratively in Nix. When set, those web UI tabs become read-only because Nix generates the config file in `/nix/store`. Admin login credentials and paired clients are stored separately in `~/.config/sunshine/sunshine_state.json` and stay writable.

## Required Setup

### 1. Host

1. Configure the module in your host's `system.nix`:

   ```nix
   forge.system.sunshine = {
     enable = true;
     settings = {
       capture = "wlr";        # Sway/wlroots; avoids the portal screen picker on startup
       encoder = "vaapi";      # vaapi (AMD/Intel) or nvenc (NVIDIA)
       output_name = "<output>"; # check with: swaymsg -t get_outputs
     };
   };
   ```

2. Apply the config:

   ```bash
   cli apply system <host>
   ```

3. On first install, log out and back into Wayland (or reboot) so the new groups, udev rules, and `CAP_SYS_ADMIN` wrapper take effect.

4. Check that Sunshine is running:

   ```bash
   systemctl --user status sunshine
   ```

5. Open `https://localhost:47990`, accept the self-signed certificate, and create an admin login.

### 2. Client (Moonlight)

1. Install Moonlight:
   - **Android**: Play Store or F-Droid
   - **iOS / iPadOS**: App Store
   - **Desktop**: [moonlight-stream.org](https://moonlight-stream.org/)

2. Connect the host and client to the same network (Ethernet on the host and 5 GHz / Wi-Fi 6 on mobile work best).

3. Open Moonlight and select your host. If it does not show up automatically, tap `+` and enter the host IP (`ip -4 addr`).

4. Enter the 4-digit PIN shown in Moonlight at `https://localhost:47990` → **PIN**.

5. Launch **Desktop** to stream your Wayland session.

## Controls

- **Trackpad gestures (mobile)**:
  - 1-finger tap: left-click
  - 2-finger tap: right-click
  - Double-tap and drag: drag
  - 2-finger drag: scroll
  - 3-finger tap: keyboard
- **Gamepad**: Works with USB/Bluetooth controllers or Moonlight's on-screen overlay. Hold **Start** to toggle stick-as-mouse mode.

## Optional

- **Declarative apps**: Set `forge.system.sunshine.applications.apps` in Nix for custom launchers and `prep-cmd` hooks (such as focusing the target Sway output). Setting it replaces Sunshine's default app list; leave it unset to edit apps in the web UI.
- **Moonlight quality settings**: Match your output resolution (or `1080p`), `60+ FPS`, `HEVC` (or `AV1` if supported), `15–30 Mbps` on Wi-Fi, and **Trackpad** touch mode.
- **Pin direct touch to one monitor (Sway)**: Only needed for **Direct Touchscreen** mode on multi-monitor setups. Run `swaymsg -t get_inputs` while connected, then add this to your Sway config:

  ```text
  input "<id>" map_to_output "<output>"
  ```

- **Match client aspect ratio (Sway headless output)**:

  ```bash
  swaymsg create_output
  swaymsg -t get_outputs
  swaymsg output <HEADLESS-N> mode <W>x<H>@<HZ>Hz
  # when done:
  swaymsg output <HEADLESS-N> unplug
  ```

- **Remote access**: Use a private VPN (Tailscale or WireGuard) instead of opening Sunshine ports to the internet.
- **Idle / lock**: Active input keeps the session awake, but if the screen is already locked or powered off (DPMS), unlock/wake it first.

## Troubleshooting

```bash
systemctl --user status sunshine
journalctl --user -u sunshine -n 100
groups                             # should include uinput and input
ls -l /dev/uinput                  # check group uinput permissions
getcap /run/wrappers/bin/sunshine  # should show cap_sys_admin=p
swaymsg -t get_outputs             # list active outputs and modes
```
