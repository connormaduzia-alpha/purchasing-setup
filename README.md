# Purchasing setup

The installer and downloads for the Purchasing app.

**Use the setup guide you were sent.** It has the one line to paste and every step after it.

## Mac (macOS 13.5 or newer)

- The line from the setup guide installs Purchasing into your own home folder. It never asks for an
  admin password, and it checks the download against its SHA-256 before installing anything.
- Running the line again repairs the app and keeps your settings and history.
- New versions arrive through the app's own **Update** button.
- To remove it: open Purchasing, then **Purchasing → Uninstall Purchasing…** in the menu bar.

## Windows (Windows 11)

- The line from the setup guide, pasted into PowerShell, installs Purchasing into your own user
  folder. It never asks for an admin password, and it checks the download against its SHA-256 before
  installing anything.
- Running the line again repairs the app and keeps your settings and history.
- New versions arrive through the app's own **Update** button.
- To remove it: **Settings → Apps → Installed apps → Purchasing → Uninstall**.

## What is in this repository

- `install.sh`: the Mac installer. `install.ps1`: the Windows installer.
- `stable.json`, `beta.json`: which version each channel is on, where its download is, and its SHA-256.
- `signatures/`: the signature of each channel file. The app installs an update only if it is signed.
- Releases: the built app, one download each for Apple silicon Macs, Intel Macs, Windows PCs with
  Intel or AMD chips (x64), and Windows PCs with Arm chips.

There are no passwords, keys or campus data here, and the app does nothing without a setup code.
