[← Back to the README](../README.md) · **English** · [Español](terminal.es.md)

# Terminal

Tabs, split panes, search, command palette, 11 themes plus the ones you make yourself, JetBrains Mono with the Nerd Fonts icons for prompts (or any installed font, at the size you want), session restore.

The interface is in English by default; Spanish, Brazilian Portuguese, French and German can be chosen in Settings.

Settings > About shows the version, with a button to copy it when you report a problem. It also opens from the palette and, on macOS, from the BloodyTerm menu.

The shortcuts on this page are the ones for macOS. On Windows and Linux, open the command palette with Ctrl+Shift+P and search for the action; you can give it a shortcut in Settings > Shortcuts.

## Updates

Once a day, and 20 seconds after opening if it is due, BloodyTerm looks on GitHub for a new version. If there is one it downloads it and "Restart to update" appears at the bottom of the sidebar and in Settings > About. Nothing is installed until you press it: then it closes, asking first if something is still running, installs, and opens again with your tabs. What was running in them ends, as when quitting.

- With other BloodyTerm windows open it asks you to close them first.
- If it cannot be installed, the version you had opens again and tells you. If that repeats, install the new one over it by hand.
- With the `.deb`, or if BloodyTerm is in a folder you cannot write in, it only tells you and opens the download page.
- "Check for updates" in the palette or in About looks right away. In About you can turn off the daily one.

How each download is checked is in [Security and your data](security.md#updates).

## If the video card fails

On Windows, if the video card refuses to draw the window, as some drivers of virtual machines do, the processor draws it. About says so. It is slower with a lot of text; updating the driver of the card may fix it.

## Copying and pasting

Selecting text copies it, and right click pastes. To copy only when you ask, turn off Settings > Behavior > Copy when selecting: then right click copies if something is selected, and pastes if not. If you would rather have right click do nothing, turn off "Right click copies or pastes", in the same place.

On Windows and Linux, Ctrl+C copies if something is selected and removes the selection; if not, it interrupts the program, as always. So with a selection on screen it takes a second Ctrl+C to interrupt. Ctrl+Shift+C always copies, and Ctrl+V or Ctrl+Shift+V paste. On macOS they are ⌘C and ⌘V, and ⌃C always interrupts.

## Speed and processor use

While nothing happens the window sleeps until a key is pressed or a program writes something. What uses the processor then is the blinking cursor, because each step draws the window again: it stops, lit, after 10 seconds without activity. To use the least, turn off "Blinking cursor" in Settings.

On a computer or a virtual machine without a graphics card, the processor does all the drawing, so turning it off is noticeable there.

## Accents on macOS

Hold a letter and choose with its number, the arrows or the mouse, as in any other app: the letter is replaced, not doubled. It works in the terminal, also inside programs that hide the cursor, and in every field.

Letters without accents repeat, and Settings > Behavior can make all of them repeat.

The letter is replaced by sending a Backspace and then the accented one. A program that uses Backspace for something else may behave differently.

<img src="screenshots/accents.png" width="440" alt="The accent menu over a terminal">

## Buttons

Saved commands in a bar below the panes. A click sends the command to the session, or to the whole group if you are writing in several; right click or the pencil edits them.

They can have several lines, leave the command without Enter, and ask before sending. Each one appears in the palette and can have its own shortcut in Settings.

They are not sent to a closed session or to one that has not logged in yet. A button can also run a script; in that case, only in the pane you are using.

## Writing in several sessions

⇧⌘I sends what you type or paste to every open SSH session, and ⌃⌘I to the panes of the tab. A red strip says how many; there you can remove a pane or stop.

A new session does not join the group by itself, and one that is still asking for the password neither receives nor shares what you type. It is never on when the app reopens.

## Command window

⇧⌘E opens a strip at the bottom to write a command without hurry and send it with Enter to the session you are looking at, or to all of them; the button on the left chooses, and in red it says how many.

"All" means every terminal open in the window, including the ones of this computer; closed ones and those still asking for the password receive nothing.

⇧Enter or ⌃Enter add a line, the up and down arrows bring back what was sent, and Esc returns to the terminal. Several lines go together, like a paste.

What you write and what was sent are not saved to disk, and "all" is turned off when BloodyTerm closes.

## Session recording

⇧⌘L records the pane as text in a file that only your user can read; a red dot shows it. In Settings you can record every SSH session and choose the folder. It saves what appears on screen, not the keys.

Full screen programs (`vim`, `less`, `man`, `tmux`) leave only a note. If the session drops and comes back, it goes on in the same file.

## History and recording per session

The "Terminal" page of an SSH, telnet or serial session's form sets how many lines it remembers (100 to 200000; empty uses the one in Settings), whether it records when connecting, in which file, and whether it keeps the colors.

The name accepts SecureCRT's substitutions, for example `~/logs/%F/%S %Y-%M-%D.log`; empty is a new file each time. If the file already exists, it adds to the end: it never erases it.

It can also put the time on each line (not when keeping colors) and start a new file at midnight: if the name does not include the date, it is added.

Two panes of the same session do not get mixed: the second one records in `name (2).log`. If the name does not work on this computer, like `C:\...` on a Mac, it records in the usual folder and says so.

The new history size applies from the next tab you open. Recording starts when the connection opens, so it includes the password prompt.

In SSH what you type there is not shown and is not recorded; in telnet and serial it depends on whether the other side shows it.
