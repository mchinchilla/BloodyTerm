[← Back to the README](../README.md) · **English** · [Español](files.es.md)

# Files

## Files

Two panes, this computer and the remote one. Browse, upload and download files and whole folders, create, rename and delete, see the progress and stop. The checkbox selects; the name of a folder opens it.

It never replaces a file without asking, and an interrupted copy never leaves a half-written file under the real name. On this computer deleting means moving to the Trash (on Linux, with `gio`); on the server it is permanent. If something cannot go to the Trash, for example because it does not fit or is in a Windows network folder, it says so and does not delete it.

## Drag and drop

Drag a row to the other pane to upload or download it. If it is checked, everything checked goes with it. The pane where it will land lights up, and Esc cancels.

![Two marked files on their way to the server](screenshots/drag.png)

You can also drag files and folders from Finder, or from File Explorer on Windows or the file manager on Linux, to the server's pane: they are uploaded to the folder that is open there.

On macOS it works the other way too: drag from the server's pane out of the window and drop on a Finder folder. The download starts when you drop, and its progress shows in BloodyTerm. While it runs, the folder shows a file ending in `.bloodyterm-part`. If the name is already taken, Finder picks another one, such as `index 2.html`.

It works like the Upload and Download buttons: it always copies, the original stays, and it asks before replacing a file.

On Windows, drag from the server to a File Explorer folder or to the desktop. The files are first downloaded to a temporary folder, with the progress in BloodyTerm; then File Explorer copies them from there and the temporary folder is deleted. Meanwhile they take twice the space. Keep BloodyTerm open until it ends. Other programs may not accept them.

On Linux it is the same: when you drop, the files are first downloaded to `~/.cache/bloodyterm`, and only then the other program is told, so it takes a moment to react. What was left there is deleted the next time you drag, after an hour. It needs X11 or XWayland, which nearly every desktop has.

## FTP and FTPS

Chosen when creating the session, or typed in ⌘N: `ftp://user@host`, `ftps://host:990`. They have no terminal: opening the session shows its files, with the same features as over SFTP.

Encryption can start after the greeting (the usual, port 21) or from the beginning (port 990). Without a user it logs in as anonymous; with one, the password has to be saved in the session.

## Resuming interrupted copies

If the connection drops, it logs in again and goes on from where it was. Also after closing the app, if the same file is copied again.

What was already copied is kept as `name.….bloodyterm-part` and is only resumed if the original has not changed; if it has, it starts over.

Stopping deletes that leftover; discarding an interrupted copy, or changing the original, leaves it in the folder and it has to be deleted by hand. Files under 1 MB are copied whole again.

## Dates and repeated copies

Copies keep the date of the original. When a folder is copied again, files with the same size and date are skipped, and it only asks about the different ones.

If a server does not allow setting the date, BloodyTerm writes down which date each uploaded file ended up with, in the `dates` folder of its data, and only copies it again if it changed on either side.

If the server does not even report the date, everything is copied every time.

## Synchronizing folders

In one direction only, from this computer to the server or the other way around. First it compares by size and date and shows what it will copy, replace and leave as is.

Deleting what is left over is separate and off by default; it is not offered if the source is empty or has unreadable names, or if the destination is a home folder, and it is not done if any copy failed.

Names that differ only in case or in how an accent is written are left as they are.

## Leaving things out when synchronizing

Patterns separated by commas, like `.git/, node_modules/, *.log`. What matches is neither copied nor deleted on either side, and a folder that contains it is not deleted whole.

A name matches at any depth; with `/` at the start or in the middle, from the synchronized folder; with `/` at the end, only folders. `*` is anything and `?` is one letter.

There is no `**` or `!`, and it tells you if you write them. You can paste a whole `.gitignore`. Each saved session remembers its own.

## Permissions

Shown in the list and changed with checkboxes or with the number, on both sides and on several files at once. With different files, what you do not touch stays as it was in each one.

It does not follow links, and it keeps setuid, setgid and sticky; if the server removes them, it says so.

For a folder you can choose whether to change only the folder or everything inside too, and then whether that means everything, only folders or only files.

Applied to everything, a file only gets execute if someone already had it, like the `X` in `chmod`. If you stop it halfway, it warns that a part has already changed.

## Browsing while copying

You can go into other folders on the server and add copies without waiting. It uses a second connection, opened only if you browse during a copy and closed when it ends.

If the server does not accept another one, it says so and the folder opens when the current copy ends; it does not try again until you reconnect.

Creating folders, renaming, deleting and changing permissions on the server wait their turn in the queue.
