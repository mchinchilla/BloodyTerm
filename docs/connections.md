[← Back to the README](../README.md) · **English** · [Español](connections.es.md)

# Connections

## Sessions

Saved in folders in the sidebar, with host, user, port, key, jump host and tunnels (`L8080:localhost:80`, `R…`, `D1080`). It also picks up the aliases in `~/.ssh/config` and addresses typed by hand (`user@host:port`).

## SSH

Each session is a tab. If it drops, it reconnects by itself, waiting 1 to 30 seconds between attempts, up to 30 attempts; Enter tries now and Esc stops it.

It does not reconnect if you logged out, if the session never got to open, or if the password was rejected. If several panes of the same host drop, one logs in first and the others wait; on macOS and Linux they then use its connection, and on Windows each one opens its own. It can be turned off in Settings.

On Windows, a session whose `~/.ssh/config` already has a `LocalCommand` does not reconnect by itself: BloodyTerm needs that option to know when ssh logged in, and leaves yours in place.

Splitting a remote pane opens another one on the same host.

## Telnet and serial port

Chosen when creating the session, or typed in ⌘N: `telnet host 2001`, `/dev/cu.usbserial-10 115200`, which on Windows is `COM3 115200` and on Linux `/dev/ttyUSB0 115200` (your user must be in the `dialout` group, or `uucp` on some systems). For serial you can set speed, format (`8N1`) and flow control, and a port is never opened twice. Break is in the palette.

If the network drops or the cable is unplugged, it reconnects by itself; if the other side closes, it waits for Enter. They do not transfer files.

## Saved passwords

Optional, in the macOS Keychain, Windows Credential Manager or the Linux keyring. With one saved, the terminal and the files connect with one click.

When a saved SSH session asks for its password, a dialog lets you type it and choose **Save password**. It is saved only once it has let you in. Cancel leaves the question in the terminal. You can also type it in the session itself, which is the only way in FTP. If the session has no user, or the server asks in an unusual way, the question stays in the terminal.

On Linux it needs `secret-tool` (package `libsecret-tools`, or `libsecret` on some systems) and a keyring such as GNOME Keyring or KWallet.

## Import from SecureCRT

From the command palette. It brings name, folder, host, user and port of the SSH2 sessions, and does not repeat the ones you already have. It only reads the SecureCRT folder.
