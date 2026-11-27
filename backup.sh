#!/bin/bash

# --- Configuration ---
WEB_CONTAINER_NAME="gorgeous-golden-backend" # The container where your .env is
MARIADB_CONTAINER_NAME="gorgeous-golden-db"  # Your MariaDB container name
IMAGE_VOLUME_PATH="/app/cms/public/uploads"  # The path inside your web container to the image directory volume
BACKUP_DIR="$HOME/backups/ecker"             # Directory on your host machine to store backups
# ---------------------

# Exit immediately if a command exits with a non-zero status,
# also when an earlier command in a pipe fails (mysqldump | gzip)
set -eo pipefail

# 1. Ensure the backup directory exists
echo "Ensuring backup directory exists at: $BACKUP_DIR"
mkdir -p "$BACKUP_DIR"

# Generate a timestamp for the backup file
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# 2. Extract MariaDB credentials from the .env file
echo "Extracting MariaDB credentials from .env file..."

# This uses grep and awk to find the lines for the user and password,
# and then extracts the value after the '=' sign.
# Assumes .env is in the current directory and variables are like DB_USER=myuser
MARIADB_USERNAME=$(grep -E 'MYSQL_USER=' .env | cut -d '=' -f 2- | tr -d '\r')
MARIADB_PASSWORD=$(grep -E 'MYSQL_PASSWORD=' .env | cut -d '=' -f 2- | tr -d '\r')
MARIADB_DATABASE=$(grep -E 'MYSQL_DATABASE=' .env | cut -d '=' -f 2- | tr -d '\r')

if [ -z "$MARIADB_USERNAME" ] || [ -z "$MARIADB_PASSWORD" ] || [ -z "$MARIADB_DATABASE" ]; then
    echo "🚨 ERROR: MARIADB_USERNAME or MARIADB_PASSWORD or MARIADB_DATABASE not found or empty in .env. Aborting."
    exit 1
fi

# 3. MariaDB Backup (Dump)
MARIADB_BACKUP_FILE="$BACKUP_DIR/mariadb_dump_$TIMESTAMP.sql.gz"
echo "Starting MariaDB dump for database '$MARIADB_DATABASE' to $MARIADB_BACKUP_FILE..."

# Execute mysqldump inside the container and gzip on the host, so a failing dump
# fails the script (pipefail). The password goes in via MYSQL_PWD, not the command line.
# We use --databases to include the CREATE DATABASE statement.
docker exec -e MYSQL_PWD="$MARIADB_PASSWORD" "$MARIADB_CONTAINER_NAME" \
  mysqldump --user="$MARIADB_USERNAME" \
            --single-transaction \
            --databases "$MARIADB_DATABASE" \
            --add-drop-database \
  | gzip > "$MARIADB_BACKUP_FILE"

# A complete dump ends with "-- Dump completed"
if ! zcat "$MARIADB_BACKUP_FILE" | tail -1 | grep -q "Dump completed"; then
    echo "🚨 ERROR: MariaDB dump $MARIADB_BACKUP_FILE is incomplete. Aborting."
    exit 1
fi

echo "✅ MariaDB backup complete."

# 4. Image Volume Backup (Filesystem)
# We use docker exec to run tar inside the web container to compress the image directory.
# We then use docker cp to copy the compressed archive to the host.

IMAGE_ARCHIVE_NAME="images_backup_$TIMESTAMP.tar.gz"
IMAGE_ARCHIVE_PATH_IN_CONTAINER="/tmp/$IMAGE_ARCHIVE_NAME"

echo "Starting image volume backup from $IMAGE_VOLUME_PATH..."

# Create a gzipped tar archive of the image volume inside the container's /tmp
docker exec "$WEB_CONTAINER_NAME" sh -c \
  "tar -czf $IMAGE_ARCHIVE_PATH_IN_CONTAINER -C $(dirname $IMAGE_VOLUME_PATH) $(basename $IMAGE_VOLUME_PATH)"

# Copy the archive from the container to the host backup directory
docker cp "$WEB_CONTAINER_NAME:$IMAGE_ARCHIVE_PATH_IN_CONTAINER" "$BACKUP_DIR/$IMAGE_ARCHIVE_NAME"

# Clean up the temporary archive inside the container
docker exec "$WEB_CONTAINER_NAME" rm "$IMAGE_ARCHIVE_PATH_IN_CONTAINER"

echo "✅ Image volume backup complete."

# 5. Final Confirmation
echo "-------------------------------------"
echo "🚀 Backup successful!"
echo "Files located in: $BACKUP_DIR"
echo "  - Database: $(basename $MARIADB_BACKUP_FILE)"
echo "  - Images: $(basename $IMAGE_ARCHIVE_NAME)"
echo "-------------------------------------"
