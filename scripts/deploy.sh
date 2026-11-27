#!/bin/bash
# Deploy gorgeous-golden. Run from the repository root on the server (~/ecker).
# Stops on the first error, so nothing is redeployed without a working backup.
set -eo pipefail

# Backup of database and uploads to ~/backups/ecker
./backup.sh

git pull
docker build -t backend .
docker compose down
docker compose up -d
