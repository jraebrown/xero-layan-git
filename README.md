# This is XeroLinux's Layan Rice

### Disclaimer

I would like to clarify one very important aspect of ricing. We use custom themes, and those might not get updated very often, if at all by their respective developers/artists, which might result in some parts of the system and apps not to get themed correctly. That, my friends, is unfortunately out of our hands.

### Supported Distros

The installer auto-detects and supports **Arch Linux**, **Fedora KDE**, and **Debian 13 with KDE Plasma**.

### Fedora Notes

Before running the installer on Fedora KDE, make sure the **RPM Fusion** repositories (both **free** and **nonfree**) are enabled. Some packages and codecs depend on them. See the [RPM Fusion setup guide](https://rpmfusion.org/Configuration).

### Debian Notes

Debian support targets **Debian 13 (Trixie) with KDE Plasma**. The installer uses Debian's configured APT repositories and installs the required packages automatically.

### Installation

To apply this rice on **Arch Linux**, **Fedora KDE**, or **Debian 13 KDE** (the installer auto-detects the distribution), follow this:

```bash
git clone https://github.com/xerolinux/xero-layan-git
cd xero-layan-git/ && ./install.sh
```

![XeroLayan](https://i.imgur.com/mEjZTmG.jpeg)
