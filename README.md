# StaxRip AppImage for Linux (unofficial)

Run the **unmodified Windows release** of [StaxRip](https://github.com/staxrip/staxrip)
on Linux with Wine, packaged as a single AppImage of about 1 MB.

> This is an unofficial project and is not affiliated with the StaxRip project.

**The AppImage contains no third-party code.** It holds only the launcher from this
repository and a list of pinned components. On the first start, your machine downloads
StaxRip, Wine, 7-Zip, winetricks and the Microsoft .NET Framework 4.8 from their official
sources, verifies their SHA-256 hashes and installs them locally. Nothing is installed
before you accept the licenses.

```
chmod +x StaxRip-2.52.6-x86_64.AppImage
./StaxRip-2.52.6-x86_64.AppImage
```

## First start

1. A dialog lists every component with version, source, license, download size (about
   1.1 GB) and disk space (about 7 GB). Installation starts only after
   **Accept and install**.
2. The launcher checks the free disk space, downloads the components with a progress
   bar (an interrupted download resumes on the next start) and verifies each file
   against its pinned hash. A mismatching file is deleted and the setup stops.
3. It unpacks Wine and StaxRip, creates the Wine prefix and installs .NET Framework 4.8.
   The downloads are deleted afterwards.

This takes about 4–5 minutes plus the download time. Later starts take a few seconds.

| Component | Source | License |
|---|---|---|
| StaxRip | github.com/staxrip/staxrip (releases) | MIT (bundles tools under their own licenses) |
| Wine (portable build) | github.com/Kron4ek/Wine-Builds | LGPL-2.1-or-later |
| 7-Zip for Linux (unpacks StaxRip) | github.com/ip7z/7zip (official 7-Zip releases) | LGPL-2.1-or-later, BSD, unRAR restriction |
| winetricks | github.com/Winetricks/winetricks | LGPL-2.1-or-later |
| .NET Framework 4.0 + 4.8 | Microsoft | Microsoft software license terms |

Versions, URLs and hashes are fixed in `components.lock` inside the AppImage
(`--components` shows them). The launcher never fetches version lists or code from
anywhere else; updates come as a new AppImage. Settings and the prefix are kept.

## Usage

```
StaxRip.AppImage                                   # GUI
StaxRip.AppImage ~/Videos/movie.mkv                # open a file (Linux paths are converted)
StaxRip.AppImage ~/Videos/movie.mkv -StartEncoding -ExitWithoutSaving   # unattended job
```

In StaxRip's file dialogs your Linux file system is drive `Z:`.

| Launcher option | Effect |
|---|---|
| `--accept-licenses` | accept the component licenses without a dialog (scripts) |
| `--download-only` | only download and verify the components |
| `--components` | list components, versions, sources, licenses and their state |
| `--winecfg` / `--regedit` | Wine configuration / registry of the StaxRip prefix |
| `--wine <cmd…>` | run a command with Wine in the StaxRip prefix |
| `--kill` | terminate all Wine processes of the prefix |
| `--reset-prefix` | recreate the Wine prefix (settings are kept) |
| `--uninstall-runtime` | delete the prefix and downloaded components (settings are kept) |
| `--data-dir`, `--help` | print the data directory / help |

| Environment variable | Effect |
|---|---|
| `STAXRIP_DATA` | data directory (default `~/.local/share/staxrip-appimage`) |
| `STAXRIP_DOWNLOADS` | directory with (or for) the downloads; verified files found there are used |
| `STAXRIP_KEEP_DOWNLOADS=1` | keep the downloads after installation |
| `STAXRIP_ACCEPT_LICENSES=1` | same as `--accept-licenses` |
| `STAXRIP_WINEPREFIX` | use a different Wine prefix |
| `STAXRIP_DPI` | DPI for Wine, e.g. `144` for 150 % scaling |
| `STAXRIP_DEBUG=1` | write a trace of the launcher to `launcher.log` |

### Offline installation

```
# on a machine with internet access
STAXRIP_DOWNLOADS=/media/usb/staxrip-dl ./StaxRip-2.52.6-x86_64.AppImage --download-only
# on the target machine
STAXRIP_DOWNLOADS=/media/usb/staxrip-dl ./StaxRip-2.52.6-x86_64.AppImage
```

Files in a directory given with `STAXRIP_DOWNLOADS` are never deleted.

### Data directory

```
~/.local/share/staxrip-appimage/
├── prefix/        Wine prefix with .NET Framework 4.8
├── settings/      StaxRip settings: templates, profiles, plugins, scripts
├── runtime/       wine/, opt/StaxRip/, 7zip/
└── launcher.log
```

If a directory `<AppImage name>.home` exists next to the AppImage, the AppImage runtime
uses it as `$HOME`, so everything stays next to the AppImage (portable mode).

## Requirements

- x86_64 Linux with glibc ≥ 2.25, X11 or Wayland with XWayland
- FUSE (`fusermount`/`fusermount3`), otherwise start with `--appimage-extract-and-run`
- `curl`, `tar`, `xz`, `sha256sum`; freetype, fontconfig, libX11
- `python3` for the Wine locale patch (without it everything works, but audio tracks
  without a language can get a wrong language tag)
- optional: `zenity` or `kdialog` for dialogs; without them the launcher asks in the
  terminal

## How it works

- StaxRip is a .NET Framework 4.8 WinForms application. The real .NET Framework 4.8 is
  installed with winetricks; wine-mono is not compatible enough (jobs fail in mkvmerge
  because of empty language tags).
- Wine: Kron4ek's `staging-amd64-wow64` build, so no 32-bit host libraries are needed.
- StaxRip always runs as `S:\StaxRip\StaxRip.exe`, with drive `S:` pointing to
  `runtime/opt`. StaxRip binds its settings to this startup path. The settings directory
  is preset in the registry, so StaxRip asks no questions on the first start.
- `tools/patch-locale-nls.py` patches Wine's `locale.nls` after the download. Some
  cultures in it have empty names (`apc`, `mww` …), and StaxRip's language detection
  matched them with every file path.
- `WINEPATH` contains StaxRip's VapourSynth folder. Without it, Wine cannot resolve the
  forwarded exports `python3.dll` → `python314.dll` (VSScript error).
- The launcher waits for all Wine processes before it exits, so the AppImage stays
  mounted while encoders or muxers are still running.

## Known limitations

- GPU encoders (NVEncC, QSVEncC, VCEEncC) are not expected to work under Wine. The CPU
  encoders (x264, x265, SVT-AV1, aomenc, rav1e, vvenc …) work.
- StaxRip's built-in update function does not apply; update by using a newer AppImage.

## Building

```
sudo apt install curl xz-utils python3 librsvg2-bin     # + xvfb xdotool for SMOKE_TEST
./build.sh                                  # latest StaxRip release
STAXRIP_VERSION=v2.52.6 SMOKE_TEST=1 ./build.sh
```

The output goes to `dist/`. The build downloads each component once to pin its hash and
size in `components.lock` (cached in `build/dl`, not packed into the AppImage) and checks
the Microsoft installers against known hashes. `SMOKE_TEST=1` runs
`tests/smoke-test.sh`, which sets up everything in a fresh data directory and checks that
the StaxRip main window appears.

Pinned versions can be changed with `WINE_VERSION`, `WINE_FLAVOR`, `WINETRICKS_VERSION`,
`SEVENZIP_VERSION` and `STAXRIP_VERSION`.

## Repository layout

```
appimage/AppRun                  launcher
appimage/staxrip.desktop         desktop entry
appimage/staxrip-appimage.svg    icon (own artwork, not the StaxRip logo)
appimage/*.appdata.xml           AppStream metadata
tools/patch-locale-nls.py        Wine locale.nls patch
tests/smoke-test.sh              end-to-end start test
LICENSE                          MIT license of this repository
build.sh                         build script
```

## License

The code in this repository (launcher, build script, patch script, test, icon) is
licensed under the [MIT License](LICENSE).

The components the AppImage downloads on the first start are not part of this
repository and keep their own licenses (see the table above, `--components` and
`NOTICE.txt` in the AppImage). StaxRip is a project of its own authors; this repository
is not affiliated with it.
