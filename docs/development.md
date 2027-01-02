[← Back to the README](../README.md) · **English** · [Español](development.es.md)

# Development

## Building

It needs Blood 0.0.27 and OpenSSH (`ssh` in the PATH). On Ubuntu 24.04 or Debian 13, `sh scripts/linux-deps.sh` installs the rest; then build with `BLOOD_CC=clang-19`.

On Windows it also needs `libcurl`: `scripts\curl.ps1 -Arch x64` (or `arm64`) downloads and builds it, only with FTP and with Windows' own encryption. Run it in the same Visual Studio prompt where you will build BloodyTerm.

    blood pkg fetch
    blood build bloodyterm.main -o build/bloodyterm
    ./build/bloodyterm

`scripts/install.sh` builds and installs it for your user on macOS or Linux; `--uninstall` removes it.

## Before sending a change

    blood check
    blood lint
    blood test

The copy, resume and synchronize tests can also run against an FTP server; it is explained in `src/sftp_tests.blood`.

## What has been tested

Daily use has only been on macOS with Apple Silicon; the Intel half has only been tried under Rosetta.

On Windows, x64 and ARM64, every change is built, installed, opened, typed in and connected over SSH, with a key and with a saved password, to a server on the same machine, also after the connection drops; copying files is tested on x64. Dragging between the panes, and from and to File Explorer, is tested on both, and so are renaming and copying a folder there and back over FTPS. Copying and resuming over FTP is tested on x64.

Telnet is tested there on both, against a server on the same machine: typing, Break, resizing, a cut and a close. The serial port was tried by hand on x64 with two virtual ports joined to each other (com0com), and on ARM64 only with a port that does not exist; never with a real adapter.

Scripts are tested there on both, against that Telnet server and over SSH: reading exact text, keys, clipboard, tabs, session log, dialogs, recording, stopping and running on connect. Choosing a file from a script has not been tried on Windows.

Nobody has used it there with real servers yet; OpenSSH does not share connections on Windows, so the files cannot use a password already typed in the terminal: save it in the session.

That needs OpenSSH 8.4 or later; a Windows 10 without updates has an older one.

On Linux, x64 and ARM64, every change is built and tested on Ubuntu 24.04, also copying over FTP. The `.deb` and the AppImage, built on Ubuntu 22.04, are installed and opened on 22.04 and 24.04, on a virtual screen (X11): typing with accents, selecting and pasting, SSH with a key, with a saved password and with one typed in the dialog, reconnecting, a serial port that is not a real one, Telnet, the scripts, choosing a file, importing from SecureCRT, moving files to the Trash, a folder there and back over FTPS, and dragging files both ways with Thunar. The ARM64 ones were also tried by hand on Debian 13 and Fedora 43, and dragging with a Qt file manager (PCManFM-Qt).

Nobody has used it on a real Linux desktop yet, nor with a real graphics card, and dragging has not been tried with Wayland programs. Importing from SecureCRT was tried with made-up sessions. Choosing files is tested with `zenity` and with KDE's own window (`kdialog` with Plasma 5, and by hand with Plasma 6), but not inside a whole KDE desktop. It opens through X11 or XWayland, and through Wayland only if there is no X11 or with `BLOODYTERM_WAYLAND=1`: there, GNOME gives it no title bar and files are not dragged with other programs. There is no screen reader support on Linux.

Speed was measured by hand for 0.1.16, on a Mac with Apple Silicon and on Linux ARM64 without a graphics card: showing 58 MB of text on the Mac went from 105 seconds to 0.4. On Windows it was measured for 0.1.17 on GitHub's machines, which have no graphics card: it is usually faster than 0.1.16 with a lot of text, but it varies a lot between measurements. It has not been measured on a real computer with Windows, and the automatic tests do not check it.

Updating is tested on Windows x64 and ARM64, and on Linux with the AppImage: a program from before finds this version on a server of the same machine, downloads it, closes, installs it and opens it again; on Windows, also one that cannot be installed. On macOS it was tried by hand for 0.1.18, along with files that were cut, changed or signed by somebody else. On Windows, a video card that refuses the shaders is imitated with a library (`scripts/broken-card.c`).

To compare versions on Windows, x64 and ARM64: `gh workflow run bench.yml -f versions="0.1.16 0.1.17"`; with `-f run=NUMBER` it also measures the installers of that run of `windows.yml`. The numbers are in the log of the run, and only serve to compare versions with each other.

## Adding a language

English is the key of every text, so it needs no table. To add another language:

1. Copy `src/lang_es.blood` to `src/lang_XX.blood`, rename its constant and translate the second text of each pair. Keep every `{}`.
2. In `src/i18n.blood`, add a line to `LANGS` and one to `lookup`.
3. In `src/i18n_tests.blood`, add its `check_words`. `blood test` fails if a text or a `{}` is missing.

It then appears by itself in Settings.

## Releasing

The version goes in `package.blood` and in `src/about.blood`, which is what the app shows; `blood test` fails if they differ.

`sh scripts/notarize.sh` builds for both kinds of Mac, signs, has everything notarized and leaves two disk images in `build/release` that open without warnings or `xattr`. Before the first time you need a "Developer ID Application" certificate and `xcrun notarytool store-credentials bloodyterm`, which keeps the access in the Keychain. Without that, `scripts/app.sh` builds the app with a signature that only works on the same Mac.

The Windows installers come from the `windows` workflow on GitHub, as artifacts of each run. On a Windows machine, `scripts/setup.ps1` makes one with Inno Setup 6.

The Linux packages come from the `linux` workflow. `sh scripts/linux-package.sh` makes them for the computer it runs on.

`sh scripts/publish.sh VERSION COMMIT FOLDER NOTES` takes the 8 files in a folder, signs the list that the updates read (`BloodyTerm-update.txt`), publishes the release and checks what anybody downloads. The key is in `~/.bloodyterm-release/update.pem`, with a spare one in `spare.pem`: the program accepts both (`KEYS` in `src/update.blood`). **They are not in the repository, and without one of them the installed copies can no longer update themselves**: keep a copy somewhere else.
