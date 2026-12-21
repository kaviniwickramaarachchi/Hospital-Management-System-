#!/usr/bin/env bash
# Daily MySQL backup with rotation (keeps 14 daily and 8 weekly dumps) plus uploaded documents.
# Schedule with cron, for example:  30 1 * * * /opt/hms/scripts/backup.sh >> /var/log/hms-backup.log 2>&1
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -f "$ROOT/.env" ]; then set -a; . "$ROOT/.env"; set +a; fi
DEST="${BACKUP_DIR:-$ROOT/backups}"
DB_HOST="${DB_HOST:-127.0.0.1}"
mkdir -p "$DEST/daily" "$DEST/weekly"
STAMP=$(date +%Y-%m-%d_%H%M)
FILE="$DEST/daily/hms_$STAMP.sql.gz"
MYSQL_PWD="${DB_PASSWORD:-hms_password}" mysqldump -h "$DB_HOST" -u "${DB_USER:-hms}" \
  --single-transaction --routines --triggers --no-tablespaces hms | gzip > "$FILE"
if [ -d "$ROOT/backend/data" ]; then tar -czf "$DEST/daily/uploads_$STAMP.tar.gz" -C "$ROOT/backend" data; fi
if [ "$(date +%u)" = "7" ]; then cp "$FILE" "$DEST/weekly/"; fi
ls -1t "$DEST"/daily/hms_*.sql.gz | tail -n +15 | xargs -r rm -f || true
ls -1t "$DEST"/daily/uploads_*.tar.gz 2>/dev/null | tail -n +15 | xargs -r rm -f || true
ls -1t "$DEST"/weekly/hms_*.sql.gz 2>/dev/null | tail -n +9 | xargs -r rm -f || true
echo "Backup written: $FILE"
