BitDM für Linux
===============

Starten:           ./bitdm
Ins Menü:          ./menu-entry.sh
Aus dem Menü:      ./menu-entry.sh --remove

Du brauchst GTK 3, libsecret und einen Schlüsselbund, der beim Anmelden
aufgeht (GNOME Keyring oder KWallet). Unter GNOME und KDE ist alles da.

Lege den Ordner an einen Ort ohne Leerzeichen im Pfad, bevor du BitDM ins Menü
einträgst. Auf manchen einfachen Desktops öffnen sich Einladungslinks sonst
nicht.

Dieser Ordner ist nur das Programm. Deine Nachrichten liegen verschlüsselt in
~/.local/share/com.bitdm.bitdm. Für eine neue Fassung ersetzt du also einfach
diesen Ordner. Ausnahme: Liegt hier eine Datei bitdm.db, sind deine Nachrichten
in diesem Ordner. Dann nichts löschen, sondern die neue Fassung darüber
entpacken.

Ausführlich: https://github.com/Henner4746/BitDM/blob/main/secure-messenger/docs/LINUX.md


BitDM for Linux
===============

Start:             ./bitdm
Add to menu:       ./menu-entry.sh
Remove from menu:  ./menu-entry.sh --remove

You need GTK 3, libsecret and a keyring that unlocks when you log in (GNOME
Keyring or KWallet). GNOME and KDE come with all of it.

Put the folder somewhere without spaces in the path before you add BitDM to the
menu. On some simple desktops, invite links do not open otherwise.

This folder is only the program. Your messages are stored encrypted in
~/.local/share/com.bitdm.bitdm. To update, simply replace this folder.
Exception: if there is a file bitdm.db in here, your messages are in this
folder. Then delete nothing and unpack the new version on top of it.

More: https://github.com/Henner4746/BitDM/blob/main/secure-messenger/docs/LINUX.md
