# Akuru 0.1.7 · Sinhala on Ubuntu Touch

## New installation

1. Choose the bundle for your operating system. Xenial is for Ubuntu Touch 16.04.5 with Qt 5.12. Noble is for Ubuntu Touch 24.04. In Terminal, run `dpkg --print-architecture` and install the matching Click. The tested Lenovo M10 uses Xenial arm64.
2. Keep English or another text keyboard enabled. Close System Settings. In Akuru open **Settings → Help → Copy setup command**.
3. Paste the command into Ubuntu Touch Terminal and press Enter as your usual user. No ADB or sudo is needed. Setup uses Python 3, gsettings and Fontconfig. It trusts the keyboard from this app ID including future updates, so install only trusted packages.
4. Reopen Notes and the browser. Hold the keyboard globe to switch languages. In **System Settings → Language & Text → Keyboard layouts**, look for Si or සිංහල. With a physical keyboard attached, choose **On-screen keyboard**. If the old keyboard list remains cached, restart once.

The Click includes the helper. Ubuntu Touch confinement requires you to run the command once for system integration. Opening Akuru alone leaves system settings unchanged.

## Already using 0.1.7

If Sinhala already works in Notes and YouTube, no further steps are necessary. If Help does not have the copy button, put this bundle's updated `akuru-keyboard.py` directly in Downloads and run the following. Keep the existing Click installed.

```sh
python3 ~/Downloads/akuru-keyboard.py setup
```

Setup checks for a Sinhala font in a location available to apps. When needed it verifies the bundled Noto Sans Sinhala checksum, adds a user copy and refreshes Fontconfig. Xenial uses `~/.fonts`, including existing nested fonts reported by Fontconfig. A font only under `~/.local/share/fonts` can appear in Xenial Terminal while Notes and YouTube still show boxes. Noble supports the XDG font folder. Existing fonts are never moved or replaced.

Setup registers the installed keyboard directory, adds `si` once, preserves other enabled languages and selects Sinhala. It refuses to replace another Sinhala layout. The older `register` option only registers the folder. The `enable` option adds Sinhala without changing the active language or installing fonts.

## Test and troubleshoot

Type `sinhala` and press Space to get සිංහල. Tap **අ** for direct Sinhala letters or **EN** for English. If typing fails, compare with text copied from the editor that opens when you start Akuru. This private editor works without system setup. Back keeps its draft until Akuru exits. Clear text erases the draft.

Replace the final word `setup` in the copied command with `status` to check the app path, font, registration and selected language. A missing layout can indicate a different Click installation or a missing package. Check `click list | grep akuru`. Never send private notes or passwords.

## Remove the keyboard

Before uninstalling, replace the final word `setup` with `remove` and run the command. Keep another text keyboard enabled. Removal switches away from Sinhala if necessary and cleans Akuru's keyboard preferences. Uninstall the Click normally. If the app is gone already, run `python3 ~/Downloads/akuru-keyboard.py remove` with the standalone helper.

The installed font stays available to other apps. Removing the Click alone removes access to its keyboard files but may leave preferences behind. No background service runs.
