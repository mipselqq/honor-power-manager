# Honor Power Manager

Enables the stock HONOR Fn+P mode (~45 W) on AC power and uses TLP Balanced on battery. Both apply automatically after reboot.

Requires an HONOR MagicBook X16 Plus 2024 (BRI-XX, BIOS 1.09), systemd, Python 3, TLP 1.11 or newer, and the `huawei-wmi` debugfs interface.

```sh
sudo ./install.sh
```

The installer adds `/etc/tlp.d/90-honor-power-manager.conf`. Settings in `/etc/tlp.conf` take precedence.

Run `sudo ./uninstall.sh` to return HONOR to normal mode, remove the drop-in and HONOR units, and restore TLP's prior service state. For older installs without a saved state, TLP keeps its current service state. Reboot to clear any remaining runtime tuning.
