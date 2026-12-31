[← Back to the README](../README.md) · **English** · [Español](connections.es.md)

# Connections

## Sessions

Saved in folders in the sidebar, with host, user, port, key, jump host and tunnels (`L8080:localhost:80`, `R…`, `D1080`). It also picks up the aliases in `~/.ssh/config` and addresses typed by hand (`user@host:port`).

## SSH

Each session is a tab. If it drops, it reconnects by itself, waiting 1 to 30 seconds between attempts, up to 30 attempts; Enter tries now and Esc stops it.

It does not reconnect if you logged out, if the session never got to open, or if the password was rejected. If several panes of the same host drop, one logs in and the others use its connection. It can be turned off in Settings.

Splitting a remote pane opens another one on the same host.

## Telnet and serial port

Chosen when creating the session, or typed in ⌘N: `telnet host 2001`, `/dev/cu.usbserial-10 115200`. For serial you can set speed, format (`8N1`) and flow control, and a port is never opened twice. Break is in the palette.

If the network drops or the cable is unplugged, it reconnects by itself; if the other side closes, it waits for Enter. They do not work on Windows and do not transfer files.

## Saved passwords

Optional, in the macOS Keychain or Windows Credential Manager. With one saved, the terminal and the files connect with one click.

## Import from SecureCRT

From the command palette. It brings name, folder, host, user and port of the SSH2 sessions, and does not repeat the ones you already have. It only reads the SecureCRT folder.
