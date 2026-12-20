# Akuru · අකුරු

Akuru is a Sinhala Unicode font manager for Ubuntu Touch by [DushanDev](https://github.com/DushanLabs).

Preview Noto Sans Sinhala offline, compare font styles, inspect character coverage and save favorites. Import TTF, OTF, TTC, OTC or supported ZIP files up to 16 MiB. Font copies stay inside Akuru. Your system fonts and keyboard remain unchanged.

## Build

Use [Clickable](https://clickable-ut.dev/) with its Ubuntu Touch 24.04 build container and run the following from the repository root.

```sh
clickable build --arch arm64
```

The package identifier is `akuru.dushandev`. CMake builds the Sinhala translation catalog from `translations/si.ts`. ZIP support requires the Minizip runtime.

## License

Akuru is distributed under [GNU GPL v3](LICENSE). Font licenses are in [assets/licenses](assets/licenses).
