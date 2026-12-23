# Akuru · අකුරු

Akuru 0.1.7 is a Sinhala keyboard and font manager for Ubuntu Touch by [DushanDev](https://github.com/DushanLabs).

Type `ayubowan` in Singlish to get ආයුබෝවන්, switch to direct Sinhala keys, or write in English. Copy your text into another app. Tap **Fonts** to preview and compare fonts, inspect character coverage and manage a private collection. Return with **Home → Type Sinhala** to resume your draft.

The in-app keyboard works offline. For optional system typing, see [setup and removal](docs/KEYBOARD_SETUP.md). Running the setup command in Terminal enables Sinhala and installs a missing user font. Uninstalling the app leaves the font in place.

## Build

Use [Clickable](https://clickable-ut.dev/) with its Ubuntu Touch 24.04 build container and run the following from the repository root.

```sh
clickable build --arch arm64
```

The package identifier is `akuru.dushandev`. CMake builds the Sinhala translation catalog from `translations/si.ts`. ZIP support requires the Minizip runtime.

## License

Akuru is distributed under [GNU GPL v3](LICENSE). Font licenses are in [assets/licenses](assets/licenses).
