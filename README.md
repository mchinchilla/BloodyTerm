<div align="center">

<img src="brand/bloodyterm-icon-256.png" width="128" alt="">

# BloodyTerm

A native terminal with SSH sessions and file transfer over SFTP and FTP, written in [Blood](https://blood-lang.org).

**English** · [Español](README.es.md)

[**Download**](https://github.com/mchinchilla/BloodyTerm/releases/latest) · [Documentation](#documentation) · [Shortcuts](#shortcuts) · [What is missing](#what-is-missing)

</div>

![Two panes of an SSH session, with saved sessions on the left and command buttons below](docs/screenshots/terminal-en.png)

The goal is to cover what SecureCRT and SecureFX do. **This is the first stage**, and [what is missing](#what-is-missing) is listed below.

## Download

Get it from the [latest release](https://github.com/mchinchilla/BloodyTerm/releases/latest).

| Your computer | File |
|---|---|
| Mac with Apple Silicon, macOS 15 or later | `macos-arm64.dmg` |
| Mac with Intel, macOS 15 or later | `macos-universal.dmg` |
| Windows 10 (1809 or later) or 11 | `windows-x64-setup.exe` |
| Windows 11 on ARM | `windows-arm64-setup.exe` |
| Ubuntu 22.04, Debian 12 or later | `linux-x64.deb` or `linux-arm64.deb` |
| Another Linux with a desktop, from 2022 or later | `linux-x64.AppImage` or `linux-arm64.AppImage` |

- **macOS**: signed and notarized by Apple.
- **Windows**: installs for your user, without administrator rights. The installers are not signed yet, so Windows may show "Windows protected your PC": "More info", then "Run anyway".
- **Linux**: `sudo apt install ./BloodyTerm-*.deb`. The AppImage needs no installation: `chmod +x` and open it. Saving passwords needs `secret-tool` (`libsecret-tools` or `libsecret`) and a keyring such as GNOME Keyring or KWallet; choosing files, `zenity` or `kdialog`.

From 0.1.18 on it updates itself: once a day it looks for a new version, downloads it and waits for you to press "Restart to update". [How it works](docs/terminal.md#updates).

## Features

**Terminal** · [details](docs/terminal.md)

- Tabs, split panes, search, command palette and session restore.
- 11 themes plus the ones you make, and JetBrains Mono with the Nerd Fonts icons, or any installed font.
- Saved command buttons, and writing in several sessions at once.
- Selecting copies, unless you turn it off.
- Session recording to a file.
- On macOS, hold a letter to choose its accent: it is replaced, not doubled.
- In English, Spanish, Brazilian Portuguese, French and German.

**Connections** · [details](docs/connections.md)

- SSH, Telnet and serial port, with sessions saved in folders.
- Keys, jump hosts, tunnels and your `~/.ssh/config`.
- Automatic reconnection.
- Saved passwords, in the macOS Keychain, Windows Credential Manager or the Linux keyring.
- Import of SSH2 sessions from SecureCRT.

**Files** · [details](docs/files.md)

- Two panes over SFTP, FTP and FTPS, with whole folders.
- Drag and drop between the panes, and with Finder, File Explorer or the Linux file manager, both ways.
- Interrupted copies go on from where they were.
- One-way folder synchronization, with exclusions.
- Permissions, on both sides and on several files at once.

**Scripts** · [details](docs/scripts.md)

- Python 3 with SecureCRT's `crt` object.
- Recorded from what you type, and run from a button or on connect.

![File transfer: this computer on the left, the server on the right](docs/screenshots/files-en.png)

### By system

| | macOS | Windows | Linux |
|---|:---:|:---:|:---:|
| Terminal, SSH and SFTP | ✓ | ✓ | ✓ |
| Saved passwords | ✓ | ✓ | ✓ |
| Drag and drop between panes | ✓ | ✓ | ✓ |
| Drag and drop with the system's file manager | ✓ | ✓ | ✓ |
| Automatic reconnection | ✓ | ✓ | ✓ |
| Telnet and serial port | ✓ | ✓ | ✓ |
| FTP and FTPS | ✓ | ✓ | ✓ |
| Scripts | ✓ | ✓ | ✓ |

Daily use has only been on macOS with Apple Silicon. Windows is new: every change is tested there automatically, but nobody has used it yet with real servers. Linux is newer still: every change is tested there automatically, on a virtual screen, but nobody has used it yet on a real desktop. [What has been tested](docs/development.md#what-has-been-tested).

## Documentation

| Page | What it covers |
|---|---|
| [Terminal](docs/terminal.md) | Accents, buttons, command window, recording, writing in several sessions |
| [Connections](docs/connections.md) | Saved sessions, SSH, Telnet, serial port, passwords, SecureCRT import |
| [Files](docs/files.md) | SFTP, FTP, drag and drop, resuming, synchronizing, permissions |
| [Scripts](docs/scripts.md) | The `crt` object, recording scripts, scripts on connect |
| [Security and your data](docs/security.md) | What is encrypted, where passwords and settings are kept |
| [Development](docs/development.md) | Building, testing, adding a language, releasing |

## Shortcuts

| Action | macOS | Windows and Linux |
|---|---|---|
| Connect to… | ⌘N | Ctrl+Shift+N |
| New saved session | ⇧⌘N | from the palette |
| File transfer | ⌘U | Ctrl+Shift+U |
| New tab | ⌘T | Ctrl+Shift+T |
| Close pane | ⌘W | Ctrl+Shift+W |
| Close tab | ⌃⌘W | from the palette |
| Split right, down | ⌘D, ⇧⌘D | Alt+Shift++, Alt+Shift+- |
| Command palette | ⇧⌘P | Ctrl+Shift+P |
| Record the session | ⇧⌘L | from the palette |
| Write in every open SSH session | ⇧⌘I | from the palette |
| Write in the panes of the tab | ⌃⌘I | from the palette |
| New button | ⇧⌘B | from the palette |
| Show or hide the button bar | ⌃⌘B | from the palette |
| Search | ⌘F | Ctrl+Shift+F |
| Settings | ⌘, | Ctrl+, |

## What is missing

- Changing the owner; several copies at once.
- Rlogin; Zmodem and similar; automatic user and password in telnet; pauses between lines when pasting into a serial port.
- In scripts: `Screen.Print`, almost all the global options of `crt.Config`, and VBScript or JScript ones.
- Several button bars; pauses between commands; importing SecureCRT's buttons; in recordings, overwriting the previous file when connecting.
- On Windows, a session with its own `LocalCommand` in `~/.ssh/config` does not reconnect by itself, and while it asks for a password it cannot be told apart from an open one: do not write in several at once or use buttons then.
- Synchronizing in both directions at once.
- Passwords, keys, firewalls and tunnels are not imported from SecureCRT, nor are sessions other than SSH2, nor their history and recording options.
- In FTP: active mode, proxy, client certificates, and choosing another encoding for servers that do not use UTF-8. Some servers do not say which files are links, do not report dates, do not allow changing permissions or do not show hidden files.

## Security

- **A script is a program**: it can do on this computer everything your user can. Read it before running it.
- **Telnet encrypts nothing**, not even the password. **Unencrypted FTP** sends the password and the files in plain sight.
- SSH encryption and authentication are done by the **system's OpenSSH**, not by Blood.
- Saved passwords go to the macOS Keychain, Windows Credential Manager or the Linux keyring, never to a BloodyTerm file.
- There is no telemetry. Once a day it asks GitHub for the latest version, which you can turn off.

More in [Security and your data](docs/security.md).

## Building

It needs Blood 0.0.27 and OpenSSH.

```sh
blood pkg fetch
blood build bloodyterm.main -o build/bloodyterm
./build/bloodyterm
```

Installing, testing and releasing are in [Development](docs/development.md).

## Credits and licenses

BloodyTerm started from [Vein](https://github.com/DevModee/Vein), by DevModee (MIT), which provides the window, tabs, panes and themes. What is new is the sessions, the SSH integration, the SFTP client and the file view.

[MIT](LICENSE), with DevModee's copyright for Vein's code. The [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), with the icons from [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts), and Vein Sans (based on Google Sans Flex) fonts are OFL 1.1; their licenses are in `assets/fonts`. On Windows it includes [curl](https://curl.se), with its own license. The icon is our own: it is in `brand`, drawn by `scripts/icon.sh`.
