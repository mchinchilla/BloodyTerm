[← Back to the README](../README.md) · **English** · [Español](scripts.es.md)

# Scripts

Python files with SecureCRT's `crt` object, so the ones you already have may work if they are for Python 3.

They go in the folder that "Open the scripts folder" opens from the palette; each one appears there and can have its own shortcut.

They run in the session where they started even if you look at another tab, one at a time; a notice shows it and lets you stop it.

| Object | What it has |
|---|---|
| `crt.Screen` | `Send`, `WaitForString`, `WaitForStrings`, `ReadString`, `WaitForCursor`, `Get`, `Get2`, `MatchIndex`, `Synchronous`, `IgnoreEscape`, `IgnoreCase`, row, column and size |
| `crt.Session` | `Connected`, `RemoteAddress`, `RemotePort`, `Path`, `SetStatusText`, `Connect`, `ConnectInTab`, `Disconnect` |
| Each tab | `Screen`, `Session`, `Caption`, `Index`, `Activate`, `Clone`, `Close` |
| `crt.Dialog` | `MessageBox`, `Prompt` |
| `crt` | `Sleep`, `GetScriptTab`, `GetTab`, `GetTabCount`, `GetActiveTab`, `GetLastErrorMessage`, `ScriptFullName` |

If a script uses something else, it stops and says what. They need Python 3.9 or later.

On Windows, install it from [python.org](https://www.python.org/downloads/) or from the Microsoft Store; it does not need to be in the `PATH`. BloodyTerm uses the one in the `PATH` first, and then the newest one installed. On Linux it uses the `python3` in the `PATH`, and choosing files from a script needs `zenity` or `kdialog`.

## Recording a script

"Record a script, or finish and save it" in the palette saves what you type in a session as a script, waiting for each prompt.

What was typed without being fully visible on screen, like a password, is not saved: the script asks for it when it runs. What was visible is stored unencrypted, including a password typed inside a command.

What is typed in full screen programs is not recorded. If the expected prompt does not appear when it runs (for example, because you are in another folder), it stops and says so; you can edit it.

## Script on connect

Each SSH, telnet or serial session can have one, chosen when editing it. It runs by itself every time the session logs in: when opening it, splitting the pane, restoring tabs and reconnecting.

In telnet and serial it starts when the connection opens, before logging in, so it can answer the user name. If several sessions log in at once, the scripts run one at a time.

It does not run if you were already typing in that session, nor is it repeated in an automatic reconnection if the connection dropped with the script halfway or within 30 seconds.

## Sessions from a script

`crt.Session.ConnectInTab("/S \"Folder/Name\"")` opens a saved session in another tab, and `/SSH2 /L user /P port host`, `/TELNET host port` or `/SERIAL port /BAUD speed` also work.

It waits until it logs in; if it cannot, it raises an error with the reason. Passwords do not go in the script: the one saved in the session is used, or the terminal asks for it.

You always confirm a new fingerprint yourself, even if the script says `/ACCEPTHOSTKEYS`. `Connect` from a terminal of this computer opens the session in another tab and the script goes on there.

If you are in a tab the script does not use, its own tabs open without taking you away.

It cannot close its own tab, nor one of yours that is connected or running something; it can disconnect one of your sessions, if the script asks for it.

In SSH, `Connected` is true only once the session has logged in: while it asks for the password, the script cannot type there. In telnet and serial a connection is enough, so the script waits for `login:` and answers it.

You can also run a script in a session that ended, and `Connect` opens it again right there. The sessions a script opens do not run their "Script on connect".

The dialog constants (`BUTTON_YESNO`, `IDYES`, `ICON_QUESTION`…) are already defined.

## Keys and clipboard from a script

`crt.Screen.SendKeys("^c")` presses keys as in SecureCRT: `+` is Shift, `^` Ctrl, `%` Alt, `~` Enter, and names go in braces (`{F5}`, `{UP}`, `{PGDN}`, `{NUM_ENTER}`…) with repetition (`{DOWN 3}`, `^{f 50}`).

They go to the program in that tab: they do not trigger BloodyTerm's shortcuts.

If a key does not exist it raises an error and sends none; `{CAPSLOCK}`, `{NUMLOCK}`, `{SCROLLLOCK}`, `{PRTSC}`, `{HELP}` and `{BREAK}` are not available.

`crt.Clipboard.Text` reads and writes the clipboard, with `\r\n` between lines, and `Format` accepts `CF_TEXT`, `CF_UNICODETEXT` and `VDS_TEXT`, which turns typographic quotes and dashes into the ones on the keyboard.

A remote program still cannot read your clipboard.

## Recording and files from a script

`crt.Session.LogFileName = "~/logs/%S %Y-%M-%D.log"` and `crt.Session.Log(True)` record the session in that file; `Log(True, True)` adds instead of overwriting, the third argument saves it raw, with its colors, and `Log(False)` ends it.

SecureCRT's substitutions work: `%S` session, `%F` its folder, `%H` host, `%P` port, `%Y %y %M %D` date, `%h %m %s %t` time, `%%` and `%VARIABLE%`.

A name without a folder goes to the recordings folder, and with no name a new one is created there instead of asking. A file that already existed keeps its permissions.

`LogUsingSessionOptions()` uses the file chosen in the session, and does nothing if it is already recording that way. The recording goes on even if the script ends.

`crt.Dialog.FileOpenDialog(...)` opens the system window to choose an existing file, and returns empty if you cancel; it shows all the filter's types together, and from the suggested file it only uses the folder.

While that window is open, BloodyTerm is paused.

## Uploading and downloading files from a script

`crt.GetScriptTab().ConnectSftp()` opens a tab with the `sftp> ` prompt over the SSH session that is already open, without asking for the password again, and the script types `get`, `put`, `cd`, `lcd` or `ls` and reads the answer.

It starts in your home folder: use `lcd` to choose where to save. `get` overwrites a file with the same name without asking. If it drops it does not reconnect by itself, and it is not reopened the next time you open BloodyTerm.

It uses the system's `sftp` program. `crt.Screen.Send(text, True)` shows the text on screen without sending it to the session.

## Reading and changing saved sessions from a script

`crt.OpenSessionConfiguration("Folder/Name")` and `crt.Session.Config`, with `GetOption`, `SetOption` and `Save`; `Save("Folder/Other")` creates a copy.

These have an effect: `Protocol Name` (`SSH2`, `Telnet` or `Serial`), `Hostname`, `Username`, `[SSH2] Port`, `Port`, `Identity Filename V2`, the serial port ones, `Script Filename V2` with `Use Script File`, `Scrollback`, `Start Log Upon Connect`, `Log Filename V2`, `Raw Log`, `Custom Log Message Each Line` and `New Log File At Midnight`.

The others (`Description`, `Emulation`, `Log Mode`…) are saved and can be read, but change nothing, and a notice says so.

No option reads or writes passwords, and if the script changes the host, the user or the port, the password has to be typed again. `Default` is the template for the sessions scripts create.

`${VDS_CONFIG_PATH}` leads to a copy of the list, without passwords, in BloodyTerm's data folder: never to SecureCRT's.

For importers there are also `crt.Version`, `ConnectInTab("/LOCALSHELL")` and, from `SendSpecial`, `MENU_TAB_CLOSE` and `MENU_SCRIPT_CANCEL`.

## Command window from a script

`crt.CommandWindow` with `Text`, `Visible`, `SendToAllSessions` and `Send()`. `Send` adds the Enter and empties the text. Without `SendToAllSessions` it goes to the script's active tab, not to the one you are looking at.

If the script ends leaving "all" on, a notice says so; if it fails or you stop it, it goes back to how it was. It does not take the keyboard away from the terminal, nor hide while you are typing in it.

`Screen.SendSpecial("MENU_TAB_CLOSE")` in its own tab ends the script and closes the tab, if it is no longer connected.
