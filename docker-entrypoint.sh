#!/usr/bin/env bash
set -euo pipefail

# Containers have no systemd/journald, so start rsyslogd ourselves to create
# the /dev/log socket used by syslog(3) and the logger utility.
if command -v rsyslogd >/dev/null 2>&1 && ! pgrep -x rsyslogd >/dev/null 2>&1; then
    # rsyslogd needs root to bind /dev/log and write /var/log/syslog.
    sudo -n /usr/sbin/rsyslogd || true
fi

if [ "$#" -eq 0 ]; then
    exec /bin/zsh
fi

exec "$@"
