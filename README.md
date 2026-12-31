<img src="brand/bloodyterm-icon-256.png" width="128" alt="">

**English** · [Español](README.es.md)

# BloodyTerm

A native terminal with SSH sessions and file transfer over SFTP and FTP, written in [Blood](https://blood-lang.org). The goal is to cover what SecureCRT and SecureFX do; **this is the first stage**, and what is missing is listed below.

It started from [Vein](https://github.com/DevModee/Vein), by DevModee (MIT), which provides the window, tabs, panes and themes. What is new is the sessions, the SSH integration, the SFTP client and the file view.

**Download:** [latest release](https://github.com/mchinchilla/BloodyTerm/releases/latest).

- **macOS 15 or later**: `macos-arm64.dmg` for Apple Silicon, or `macos-universal.dmg`, which also runs on Intel. Signed and notarized by Apple.
- **Windows 10 or 11**: `windows-x64-setup.exe`, or `windows-arm64-setup.exe` for ARM processors. They install for your user, without administrator rights. They are not signed yet, so Windows may show "Windows protected your PC": "More info", then "Run anyway". Windows is new and does less: no Telnet, serial port, FTP, scripts or automatic reconnection.

![Two panes of an SSH session, with saved sessions on the left and command buttons below](docs/screenshots/terminal-en.png)

![File transfer: this computer on the left, the server on the right](docs/screenshots/files-en.png)

## What works

- **Terminal**: tabs, split panes, search, command palette, 11 themes plus the ones you make yourself, JetBrains Mono with the Nerd Fonts icons for prompts (or any installed font, at the size you want), session restore. The interface is in English by default; Spanish, Brazilian Portuguese, French and German can be chosen in Settings.
- **Sessions**: saved in folders in the sidebar, with host, user, port, key, jump host and tunnels (`L8080:localhost:80`, `R…`, `D1080`). It also picks up the aliases in `~/.ssh/config` and addresses typed by hand (`user@host:port`).
- **SSH**: each session is a tab. If it drops, it reconnects by itself, waiting 1 to 30 seconds between attempts, up to 30 attempts; Enter tries now and Esc stops it. It does not reconnect if you logged out, if the session never got to open, or if the password was rejected. If several panes of the same host drop, one logs in and the others use its connection. It can be turned off in Settings. Splitting a remote pane opens another one on the same host.
- **Telnet and serial port**: chosen when creating the session, or typed in ⌘N: `telnet host 2001`, `/dev/cu.usbserial-10 115200`. For serial you can set speed, format (`8N1`) and flow control, and a port is never opened twice. Break is in the palette. If the network drops or the cable is unplugged, it reconnects by itself; if the other side closes, it waits for Enter. They do not work on Windows and do not transfer files.
- **Import from SecureCRT**: from the command palette. It brings name, folder, host, user and port of the SSH2 sessions, and does not repeat the ones you already have. It only reads the SecureCRT folder.
- **Session recording**: ⇧⌘L records the pane as text in a file that only your user can read; a red dot shows it. In Settings you can record every SSH session and choose the folder. It saves what appears on screen, not the keys. Full screen programs (`vim`, `less`, `man`, `tmux`) leave only a note. If the session drops and comes back, it goes on in the same file.
- **History and recording per session**: the "Terminal" page of an SSH, telnet or serial session's form sets how many lines it remembers (100 to 200000; empty uses the one in Settings), whether it records when connecting, in which file, and whether it keeps the colors. The name accepts SecureCRT's substitutions, for example `~/logs/%F/%S %Y-%M-%D.log`; empty is a new file each time. If the file already exists, it adds to the end: it never erases it. It can also put the time on each line (not when keeping colors) and start a new file at midnight: if the name does not include the date, it is added. Two panes of the same session do not get mixed: the second one records in `name (2).log`. If the name does not work on this computer, like `C:\...` on a Mac, it records in the usual folder and says so. The new history size applies from the next tab you open. Recording starts when the connection opens, so it includes the password prompt. In SSH what you type there is not shown and is not recorded; in telnet and serial it depends on whether the other side shows it.
- **Writing in several sessions**: ⇧⌘I sends what you type or paste to every open SSH session, and ⌃⌘I to the panes of the tab. A red strip says how many; there you can remove a pane or stop. A new session does not join the group by itself, and one that is still asking for the password neither receives nor shares what you type. It is never on when the app reopens.
- **Buttons**: saved commands in a bar below the panes. A click sends the command to the session, or to the whole group if you are writing in several; right click or the pencil edits them. They can have several lines, leave the command without Enter, and ask before sending. Each one appears in the palette and can have its own shortcut in Settings. They are not sent to a closed session or to one that has not logged in yet. A button can also run a script; in that case, only in the pane you are using.
- **Scripts**: Python files with SecureCRT's `crt` object, so the ones you already have may work if they are for Python 3. They go in the folder that "Open the scripts folder" opens from the palette; each one appears there and can have its own shortcut. They run in the session where they started even if you look at another tab, one at a time; a notice shows it and lets you stop it. There is `Screen` (`Send`, `WaitForString`, `WaitForStrings`, `ReadString`, `WaitForCursor`, `Get`, `Get2`, `MatchIndex`, `Synchronous`, `IgnoreEscape`, `IgnoreCase`, row, column and size), `Session` (`Connected`, `RemoteAddress`, `RemotePort`, `Path`, `SetStatusText`, `Connect`, `ConnectInTab`, `Disconnect`), each tab (`Screen`, `Session`, `Caption`, `Index`, `Activate`, `Clone`, `Close`), `Dialog` (`MessageBox`, `Prompt`), `Sleep`, `GetScriptTab`, `GetTab`, `GetTabCount`, `GetActiveTab`, `GetLastErrorMessage` and `ScriptFullName`. If a script uses something else, it stops and says what. They need Python 3 (tested with 3.9) and do not work on Windows.
- **Sessions from a script**: `crt.Session.ConnectInTab("/S \"Folder/Name\"")` opens a saved session in another tab, and `/SSH2 /L user /P port host`, `/TELNET host port` or `/SERIAL port /BAUD speed` also work. It waits until it logs in; if it cannot, it raises an error with the reason. Passwords do not go in the script: the one saved in the session is used, or the terminal asks for it. You always confirm a new fingerprint yourself, even if the script says `/ACCEPTHOSTKEYS`. `Connect` from a terminal of this computer opens the session in another tab and the script goes on there. If you are in a tab the script does not use, its own tabs open without taking you away. It cannot close its own tab, nor one of yours that is connected or running something; it can disconnect one of your sessions, if the script asks for it. In SSH, `Connected` is true only once the session has logged in: while it asks for the password, the script cannot type there. In telnet and serial a connection is enough, so the script waits for `login:` and answers it. You can also run a script in a session that ended, and `Connect` opens it again right there. The sessions a script opens do not run their "Script on connect". The dialog constants (`BUTTON_YESNO`, `IDYES`, `ICON_QUESTION`…) are already defined.
- **Keys and clipboard from a script**: `crt.Screen.SendKeys("^c")` presses keys as in SecureCRT: `+` is Shift, `^` Ctrl, `%` Alt, `~` Enter, and names go in braces (`{F5}`, `{UP}`, `{PGDN}`, `{NUM_ENTER}`…) with repetition (`{DOWN 3}`, `^{f 50}`). They go to the program in that tab: they do not trigger BloodyTerm's shortcuts. If a key does not exist it raises an error and sends none; `{CAPSLOCK}`, `{NUMLOCK}`, `{SCROLLLOCK}`, `{PRTSC}`, `{HELP}` and `{BREAK}` are not available. `crt.Clipboard.Text` reads and writes the clipboard, with `\r\n` between lines, and `Format` accepts `CF_TEXT`, `CF_UNICODETEXT` and `VDS_TEXT`, which turns typographic quotes and dashes into the ones on the keyboard. A remote program still cannot read your clipboard.
- **Recording and files from a script**: `crt.Session.LogFileName = "~/logs/%S %Y-%M-%D.log"` and `crt.Session.Log(True)` record the session in that file; `Log(True, True)` adds instead of overwriting, the third argument saves it raw, with its colors, and `Log(False)` ends it. SecureCRT's substitutions work: `%S` session, `%F` its folder, `%H` host, `%P` port, `%Y %y %M %D` date, `%h %m %s %t` time, `%%` and `%VARIABLE%`. A name without a folder goes to the recordings folder, and with no name a new one is created there instead of asking. A file that already existed keeps its permissions. `LogUsingSessionOptions()` uses the file chosen in the session, and does nothing if it is already recording that way. The recording goes on even if the script ends. `crt.Dialog.FileOpenDialog(...)` opens the system window to choose an existing file, and returns empty if you cancel; it shows all the filter's types together, and from the suggested file it only uses the folder. While that window is open, BloodyTerm is paused.
- **Uploading and downloading files from a script**: `crt.GetScriptTab().ConnectSftp()` opens a tab with the `sftp> ` prompt over the SSH session that is already open, without asking for the password again, and the script types `get`, `put`, `cd`, `lcd` or `ls` and reads the answer. It starts in your home folder: use `lcd` to choose where to save. `get` overwrites a file with the same name without asking. If it drops it does not reconnect by itself, and it is not reopened the next time you open BloodyTerm. It uses the system's `sftp` program. `crt.Screen.Send(text, True)` shows the text on screen without sending it to the session.
- **Reading and changing saved sessions from a script**: `crt.OpenSessionConfiguration("Folder/Name")` and `crt.Session.Config`, with `GetOption`, `SetOption` and `Save`; `Save("Folder/Other")` creates a copy. These have an effect: `Protocol Name` (`SSH2`, `Telnet` or `Serial`), `Hostname`, `Username`, `[SSH2] Port`, `Port`, `Identity Filename V2`, the serial port ones, `Script Filename V2` with `Use Script File`, `Scrollback`, `Start Log Upon Connect`, `Log Filename V2`, `Raw Log`, `Custom Log Message Each Line` and `New Log File At Midnight`. The others (`Description`, `Emulation`, `Log Mode`…) are saved and can be read, but change nothing, and a notice says so. No option reads or writes passwords, and if the script changes the host, the user or the port, the password has to be typed again. `Default` is the template for the sessions scripts create. `${VDS_CONFIG_PATH}` leads to a copy of the list, without passwords, in BloodyTerm's data folder: never to SecureCRT's. For importers there are also `crt.Version`, `ConnectInTab("/LOCALSHELL")` and, from `SendSpecial`, `MENU_TAB_CLOSE` and `MENU_SCRIPT_CANCEL`.
- **Command window**: ⇧⌘E opens a strip at the bottom to write a command without hurry and send it with Enter to the session you are looking at, or to all of them; the button on the left chooses, and in red it says how many. "All" means every terminal open in the window, including the ones of this computer; closed ones and those still asking for the password receive nothing. ⇧Enter or ⌃Enter add a line, the up and down arrows bring back what was sent, and Esc returns to the terminal. Several lines go together, like a paste. What you write and what was sent are not saved to disk, and "all" is turned off when BloodyTerm closes.
- **Command window from a script**: `crt.CommandWindow` with `Text`, `Visible`, `SendToAllSessions` and `Send()`. `Send` adds the Enter and empties the text. Without `SendToAllSessions` it goes to the script's active tab, not to the one you are looking at. If the script ends leaving "all" on, a notice says so; if it fails or you stop it, it goes back to how it was. It does not take the keyboard away from the terminal, nor hide while you are typing in it. `Screen.SendSpecial("MENU_TAB_CLOSE")` in its own tab ends the script and closes the tab, if it is no longer connected.
- **Recording a script**: "Record a script, or finish and save it" in the palette saves what you type in a session as a script, waiting for each prompt. What was typed without being fully visible on screen, like a password, is not saved: the script asks for it when it runs. What was visible is stored unencrypted, including a password typed inside a command. What is typed in full screen programs is not recorded. If the expected prompt does not appear when it runs (for example, because you are in another folder), it stops and says so; you can edit it.
- **Script on connect**: each SSH, telnet or serial session can have one, chosen when editing it. It runs by itself every time the session logs in: when opening it, splitting the pane, restoring tabs and reconnecting. In telnet and serial it starts when the connection opens, before logging in, so it can answer the user name. If several sessions log in at once, the scripts run one at a time. It does not run if you were already typing in that session, nor is it repeated in an automatic reconnection if the connection dropped with the script halfway or within 30 seconds.
- **Files**: two panes, this computer and the remote one. Browse, upload and download files and whole folders, create, rename and delete, see the progress and stop. The checkbox selects; the name of a folder opens it. It never replaces a file without asking, and an interrupted copy never leaves a half-written file under the real name. On this computer deleting means moving to the Trash; on the server it is permanent.
- **FTP and FTPS**: chosen when creating the session, or typed in ⌘N: `ftp://user@host`, `ftps://host:990`. They have no terminal: opening the session shows its files, with the same features as over SFTP. Encryption can start after the greeting (the usual, port 21) or from the beginning (port 990). Without a user it logs in as anonymous; with one, the password has to be saved in the session. They do not work on Windows.
- **Resuming interrupted copies**: if the connection drops, it logs in again and goes on from where it was. Also after closing the app, if the same file is copied again. What was already copied is kept as `name.….bloodyterm-part` and is only resumed if the original has not changed; if it has, it starts over. Stopping deletes that leftover; discarding an interrupted copy, or changing the original, leaves it in the folder and it has to be deleted by hand. Files under 1 MB are copied whole again.
- **Synchronizing folders**: in one direction only, from this computer to the server or the other way around. First it compares by size and date and shows what it will copy, replace and leave as is. Deleting what is left over is separate and off by default; it is not offered if the source is empty or has unreadable names, or if the destination is a home folder, and it is not done if any copy failed. Names that differ only in case or in how an accent is written are left as they are.
- **Leaving things out when synchronizing**: patterns separated by commas, like `.git/, node_modules/, *.log`. What matches is neither copied nor deleted on either side, and a folder that contains it is not deleted whole. A name matches at any depth; with `/` at the start or in the middle, from the synchronized folder; with `/` at the end, only folders. `*` is anything and `?` is one letter. There is no `**` or `!`, and it tells you if you write them. You can paste a whole `.gitignore`. Each saved session remembers its own.
- **Permissions**: shown in the list and changed with checkboxes or with the number, on both sides and on several files at once. With different files, what you do not touch stays as it was in each one. It does not follow links, and it keeps setuid, setgid and sticky; if the server removes them, it says so. For a folder you can choose whether to change only the folder or everything inside too, and then whether that means everything, only folders or only files. Applied to everything, a file only gets execute if someone already had it, like the `X` in `chmod`. If you stop it halfway, it warns that a part has already changed.
- **Browsing while copying**: you can go into other folders on the server and add copies without waiting. It uses a second connection, opened only if you browse during a copy and closed when it ends. If the server does not accept another one, it says so and the folder opens when the current copy ends; it does not try again until you reconnect. Creating folders, renaming, deleting and changing permissions on the server wait their turn in the queue.
- Copies keep the date of the original. When a folder is copied again, files with the same size and date are skipped, and it only asks about the different ones. If a server does not allow setting the date, BloodyTerm writes down which date each uploaded file ended up with, in the `dates` folder of its data, and only copies it again if it changed on either side. If the server does not even report the date, everything is copied every time.
- **Saved passwords**: optional, in the macOS Keychain or Windows Credential Manager. With one saved, the terminal and the files connect with one click.

## What is missing

- Changing the owner; several copies at once.
- Rlogin; Zmodem and similar; automatic user and password in telnet; pauses between lines when pasting into a serial port.
- In scripts: `Screen.Print`, almost all the global options of `crt.Config`, and VBScript or JScript ones.
- Several button bars; pauses between commands; importing SecureCRT's buttons; in recordings, overwriting the previous file when connecting.
- On Windows, a session asking for a password cannot be told apart from an open one: do not write in several at once or use buttons while one is asking.
- Synchronizing in both directions at once.
- Passwords, keys, firewalls and tunnels are not imported from SecureCRT, nor are sessions other than SSH2, nor their history and recording options.
- Automatic reconnection does not exist on Windows.
- In FTP: active mode, proxy, client certificates, and choosing another encoding for servers that do not use UTF-8. Some servers do not say which files are links, do not report dates, do not allow changing permissions or do not show hidden files.

## Security

- **A script is a program**: it can do on this computer everything your user can, just as in SecureCRT. Read it before running it. BloodyTerm only runs the ones in its folder, and by itself only those you chose as a session's "Script on connect". It sends nothing to an SSH session that has not logged in yet; in telnet and serial that cannot be told.
- **Telnet encrypts nothing**, not even the password: use it only on a network you trust. That is why BloodyTerm does not save telnet passwords.
- In telnet and serial the user and password are asked for inside the session, and BloodyTerm cannot tell that from an open session: a button can land on that prompt. ⇧⌘I does not add them to the group; they are added by hand.
- **Unencrypted FTP sends the password and the files in plain sight**. A new session comes with TLS, and if the server does not offer it, it does not connect: it never falls back to plain FTP by itself.
- In FTPS, if the certificate cannot be verified, its fingerprint is shown and you are asked, before sending the user and password. The accepted fingerprint stays in the session; if it changes later, it warns you and does not log in. To compare it, on the server (or ask whoever runs it):

      openssl x509 -in certificate.pem -noout -pubkey | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64

- FTPS uses the system's `libcurl`, with TLS 1.2: with 1.3 it cannot reuse the session, and many servers require that. It only uses 1.3 if the server accepts nothing else.
- SSH encryption and authentication are done by the **system's OpenSSH**, not by Blood: Blood's cryptography has not been audited yet. Your agent, your keys, `known_hosts` and `~/.ssh/config` all apply.
- Saved passwords go to the macOS Keychain or Windows Credential Manager (on Linux, to Secret Service with `secret-tool`, untested), never to `hosts.json` or to a process's arguments. ssh receives them through `SSH_ASKPASS`, and only if that user on that host asks: a jump host, a one-time code or the fingerprint of a new host are never answered automatically. It is tried once per connection; if it is wrong, the terminal asks.
- Another program running as your user could ask the Keychain or Credential Manager for that password. On Windows nothing warns you when it happens. An SSH key with a passphrase is still safer.
- Without a saved password, SSH asks for it in the terminal, and the file view uses that already open connection through a socket in `~/.ssh/bt-*` that lasts one minute after the last session closes.
- If you did not save it, open its terminal first and the files afterwards.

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

## Building

It needs Blood 0.0.27 and OpenSSH (`ssh` in the PATH). On Linux, also the `libcurl` development files.

    blood pkg fetch
    blood build bloodyterm.main -o build/bloodyterm
    ./build/bloodyterm

`scripts/install.sh` builds and installs it for your user on macOS or Linux; `--uninstall` removes it.

Before sending a change:

    blood check
    blood lint
    blood test

The copy, resume and synchronize tests can also run against an FTP server; it is explained in `src/sftp_tests.blood`.

Daily use has only been on macOS with Apple Silicon; the Intel half has only been tried under Rosetta. On Windows, x64 and ARM64, every change is built, installed, opened, typed in and connected over SSH, with a key and with a saved password, to a server on the same machine; copying files is tested on x64. Nobody has used it there with real servers yet; OpenSSH does not share connections on Windows, so the files cannot use a password already typed in the terminal: save it in the session. That needs OpenSSH 8.4 or later; a Windows 10 without updates has an older one. It should work on Linux, but nobody has tried it.

## Adding a language

English is the key of every text, so it needs no table. To add another language:

1. Copy `src/lang_es.blood` to `src/lang_XX.blood`, rename its constant and translate the second text of each pair. Keep every `{}`.
2. In `src/i18n.blood`, add a line to `LANGS` and one to `lookup`.
3. In `src/i18n_tests.blood`, add its `check_words`. `blood test` fails if a text or a `{}` is missing.

It then appears by itself in Settings.

## Your data

Recordings stay in the `logs` folder of the data, unless you choose another; they are not deleted by themselves. Sessions are in `hosts.json`, what is left out when synchronizing in `sync.json`, buttons in `buttons.json` (unencrypted: do not store passwords in them) and settings in `settings.json`, inside `~/Library/Application Support/BloodyTerm` (macOS), `~/.local/share/bloodyterm` (Linux) or `%LOCALAPPDATA%\BloodyTerm` (Windows). `BLOODYTERM_DATA` changes that folder. There is no telemetry.

## Releasing

`sh scripts/notarize.sh` builds for both kinds of Mac, signs, has everything notarized and leaves two disk images in `build/release` that open without warnings or `xattr`. Before the first time you need a "Developer ID Application" certificate and `xcrun notarytool store-credentials bloodyterm`, which keeps the access in the Keychain. Without that, `scripts/app.sh` builds the app with a signature that only works on the same Mac.

The Windows installers come from the `windows` workflow on GitHub, as artifacts of each run. On a Windows machine, `scripts/setup.ps1` makes one with Inno Setup 6.

## Licenses

[MIT](LICENSE), with DevModee's copyright for Vein's code. The [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), with the icons from [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts), and Vein Sans (based on Google Sans Flex) fonts are OFL 1.1; their licenses are in `assets/fonts`. The icon is our own: it is in `brand`, drawn by `scripts/icon.sh`.
