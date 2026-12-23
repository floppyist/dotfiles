#!/bin/sh
# Sets up an Alpine server (Raspberry Pi) next to the PC. Run it there as root, again after every change:
#   scp -r config/server config/health config/backup scripts/signal-agent HOST:.cache/server/
#   ssh -t HOST doas sh .cache/server/server/setup.sh
#
#   health watch   every 5 minutes, problems go to a Signal chat of its own (signal-agent setup --alerts)
#   gitea-export   what the backup of the PC fetches; the PC's user may run only this as root
# Settings: gitea-export.paths and health.conf next to this folder are installed to /etc, if they are there.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
user=${DOAS_USER:-${SUDO_USER:-}}
[ "$(id -u)" = 0 ] || { echo "setup: run it as root (doas)" >&2; exit 1; }
[ -f /etc/alpine-release ] || { echo "setup: only for Alpine" >&2; exit 1; }

apk add python3 curl smartmontools signal-cli openjdk25-jre-headless libqrencode-tools runuser

install -m755 "$here/health/health-watch" /usr/local/sbin/health-watch
install -m755 "$here/signal-agent" /usr/local/bin/signal-agent
install -m755 "$here/backup/gitea-export" /usr/local/sbin/gitea-export
for f in gitea-export.paths health.conf; do
	[ ! -f "$here/$f" ] || install -m644 "$here/$f" "/etc/$f"
done
if [ -n "$user" ] && ! grep -qs gitea-export /etc/doas.conf /etc/doas.d/*.conf; then
	echo "permit nopass $user as root cmd /usr/local/sbin/gitea-export args" > /etc/doas.d/30-gitea-export.conf
	chmod 600 /etc/doas.d/30-gitea-export.conf
fi

# a shutdown leaves a mark, without it the last one was a crash
mkdir -p /etc/local.d
printf '#!/bin/sh\nmkdir -p /var/lib/health\ntouch /var/lib/health/clean\n' > /etc/local.d/health-watch.stop
chmod 755 /etc/local.d/health-watch.stop
rc-update -q add local default 2>/dev/null || true

job='*/5 * * * * /usr/local/sbin/health-watch root >/dev/null 2>&1'
if ! grep -qsF /usr/local/sbin/health-watch /etc/crontabs/root; then
	echo "$job" >> /etc/crontabs/root
	rc-service -q crond restart
fi

echo
echo "Now it finds:"
/usr/local/sbin/health-watch root --show
echo
export HOME=/root
signal-agent status >/dev/null || signal-agent setup --alerts
