#!/bin/bash
# Keep the last MAX_BACKUPS *distinct* versions of the Elden Ring save folder.
# Run hourly by systemd/user/elden-ring-backup.timer.
#
# Backups are hard-linked against each other with rsync --link-dest, so
# unchanged files take no extra space. A new backup is only made when the
# saves actually changed, and old backups are only rotated out after the new
# one has been written successfully.

set -euo pipefail

SOURCE="$HOME/.local/share/Steam/steamapps/compatdata/1245620/pfx/drive_c/users/steamuser/AppData/Roaming/EldenRing/"  # trailing slash: copy contents
DEST_ROOT="$HOME/backup/EldenRing"
MAX_BACKUPS=12

NEW="$DEST_ROOT/backup_new"
LATEST="$DEST_ROOT/backup_1"

# Refuse to run if the save folder is missing or has no save file (vanilla
# .sl2 or Seamless Coop .co2). Otherwise a moved/removed Proton prefix would
# produce empty backups that push out the good ones.
if ! compgen -G "$SOURCE*/ER0000.sl2" > /dev/null &&
   ! compgen -G "$SOURCE*/ER0000.co2" > /dev/null; then
    echo "No ER0000.sl2 or ER0000.co2 found under $SOURCE; skipping backup" >&2
    exit 1
fi

mkdir -p "$DEST_ROOT"

# Skip if nothing changed since the last backup, so the rotation keeps
# MAX_BACKUPS different versions instead of MAX_BACKUPS hourly copies of one.
# The dry run is assigned to a variable on its own so that, under set -e, a
# failing rsync stops the script instead of looking like "no changes".
if [ -d "$LATEST" ]; then
    changes=$(rsync -a --delete --dry-run --itemize-changes "$SOURCE" "$LATEST/")
    if [ -z "$changes" ]; then
        echo "Saves unchanged since last backup; nothing to do"
        exit 0
    fi
fi

# Write the new backup to a temporary folder first. If rsync fails, the
# existing backups are left exactly as they were.
rm -rf "$NEW"
if [ -d "$LATEST" ]; then
    rsync -a --delete --link-dest="$LATEST" "$SOURCE" "$NEW/"
else
    rsync -a --delete "$SOURCE" "$NEW/"
fi

# Rotate: drop the oldest, shift the rest up by one, put the new one at 1.
rm -rf "$DEST_ROOT/backup_$MAX_BACKUPS"
for ((i = MAX_BACKUPS - 1; i >= 1; i--)); do
    if [ -d "$DEST_ROOT/backup_$i" ]; then
        mv "$DEST_ROOT/backup_$i" "$DEST_ROOT/backup_$((i + 1))"
    fi
done
mv "$NEW" "$LATEST"

echo "Backed up saves to $LATEST"
