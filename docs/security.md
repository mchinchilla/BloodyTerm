[← Back to the README](../README.md) · **English** · [Español](security.es.md)

# Security and your data

## Security

- **A script is a program**: it can do on this computer everything your user can, just as in SecureCRT. Read it before running it. BloodyTerm only runs the ones in its folder, and by itself only those you chose as a session's "Script on connect". It sends nothing to an SSH session that has not logged in yet; in telnet and serial that cannot be told.
- **Telnet encrypts nothing**, not even the password: use it only on a network you trust. That is why BloodyTerm does not save telnet passwords.
- In telnet and serial the user and password are asked for inside the session, and BloodyTerm cannot tell that from an open session: a button can land on that prompt. ⇧⌘I does not add them to the group; they are added by hand.
- **Unencrypted FTP sends the password and the files in plain sight**. A new session comes with TLS, and if the server does not offer it, it does not connect: it never falls back to plain FTP by itself.
- In FTPS, if the certificate cannot be verified, its fingerprint is shown and you are asked, before sending the user and password. The accepted fingerprint stays in the session; if it changes later, it warns you and does not log in. To compare it, on the server (or ask whoever runs it):

      openssl x509 -in certificate.pem -noout -pubkey | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64

- FTPS uses the system's `libcurl` (on Windows, one that comes with BloodyTerm and uses Windows' own encryption), with TLS 1.2: with 1.3 it cannot reuse the session, and many servers require that. It only uses 1.3 if the server accepts nothing else.
- SSH encryption and authentication are done by the **system's OpenSSH**, not by Blood: Blood's cryptography has not been audited yet. Your agent, your keys, `known_hosts` and `~/.ssh/config` all apply.
- Saved passwords go to the macOS Keychain or Windows Credential Manager (on Linux, to Secret Service with `secret-tool`), never to `hosts.json` or to a process's arguments. ssh receives them through `SSH_ASKPASS`, and only if that user on that host asks: a jump host, a one-time code or the fingerprint of a new host are never answered automatically. It is tried once per connection; if it is wrong, you are asked. The dialog that asks opens only when ssh itself asks BloodyTerm, never because of a text the server sent; what you type goes to ssh through the terminal, and to no file.
- Another program running as your user could ask the Keychain, Credential Manager or the Linux keyring for that password. On Windows and Linux nothing warns you when it happens. An SSH key with a passphrase is still safer.
- Without a saved password, SSH asks for it, and the file view uses that already open connection through a socket in `~/.ssh/bt-*` that lasts one minute after the last session closes.
- If you did not save it, open its terminal first and the files afterwards.

## Updates

- Once a day BloodyTerm asks GitHub for the list of files of the latest version, and downloads the one for your computer if it is newer. Nothing about you or your sessions is sent; GitHub sees your network address and that it is BloodyTerm asking, as with any page. It is turned off in Settings > About.
- The list is signed with a key that is not on GitHub, and says the size and the SHA-256 of each file. Without a good signature, with a file that does not match, or with a version that is not newer, nothing is installed. On macOS, the app must also be signed by the same developer. An older version cannot be passed off as an update.
- The signature (Ed25519) is checked with Blood's cryptography, which has not been audited. It adds to HTTPS, which the system's `libcurl` does; it does not replace it.
- If GitHub were hiding a new version from you, BloodyTerm could not know.

## Your data

Recordings stay in the `logs` folder of the data, unless you choose another; they are not deleted by themselves.

Sessions are in `hosts.json`, what is left out when synchronizing in `sync.json`, buttons in `buttons.json` (unencrypted: do not store passwords in them) and settings in `settings.json`, inside `~/Library/Application Support/BloodyTerm` (macOS), `~/.local/share/bloodyterm` (Linux) or `%LOCALAPPDATA%\BloodyTerm` (Windows).

An update that was downloaded waits in `updates`, and `update.json` has when it last looked.

`BLOODYTERM_DATA` changes that folder. There is no telemetry.
