#!/usr/bin/env bash

# Deletes income / expense / detail rows that no bill links to (see cleanup-orphans.sql).
# These were left behind by older erase/migration runs. Run ./db-backup.sh first.
docker exec -i mysql /usr/bin/mysql -u root --password=root billDb < "$(dirname "$0")/cleanup-orphans.sql"
