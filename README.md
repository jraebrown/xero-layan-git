# This is XeroLinux's Layan Rice

### Disclaimer

I would like to clarify one very important aspect of ricing. We use custom themes, and those might not get updated very often, if at all by their respective developers/artists, which might result in some parts of the system and apps not to get themed correctly. That, my friends, is unfortunately out of our hands.

### Supported Distros

The installer auto-detects your distribution and works on **Arch Linux**, **Fedora KDE** and **Debian 13 (trixie) KDE**.

### Fedora Notes

Before running the installer on Fedora KDE, make sure the **RPM Fusion** repositories (both **free** and **nonfree**) are enabled. Some packages and codecs depend on them. See the [RPM Fusion setup guide](https://rpmfusion.org/Configuration).

### Debian 13 Notes

- Start from a Debian 13 install with KDE Plasma and `sudo` set up for your user.
- `adw-gtk3` is not in Debian's repos, so the installer builds it from source (installs `meson`, `sassc` and `ninja-build`).
- Debian 13 ships an older Plasma than Arch or the newest Fedora, so a few widgets may not look or behave the same.
- Arch-only extras such as `kwin-zones`, Apdatifier and Pacseek are skipped.

### Installation

To apply this rice on **Arch Linux**, **Fedora** or **Debian 13** (script will auto-detect), follow this :

```bash
git clone https://github.com/xerolinux/xero-layan-git
cd xero-layan-git/ && ./install.sh
```

![XeroLayan](https://i.imgur.com/mEjZTmG.jpeg)
