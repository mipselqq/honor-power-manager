#!/usr/bin/env bash
set -euo pipefail

die() {
    printf '%s\n' "$*" >&2
    exit 1
}

[[ $(id -u) == 0 ]] || die 'Run sudo ./install.sh.'
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

command -v tlp >/dev/null || die 'Install TLP 1.11 or newer.'
tlp_version=$(tlp --version)
[[ $tlp_version =~ ^(TLP[[:space:]]+version[[:space:]]+)?([[:digit:]]+)\.([[:digit:]]+) ]] &&
    (( BASH_REMATCH[2] > 1 || (BASH_REMATCH[2] == 1 && BASH_REMATCH[3] >= 11) )) ||
    die "TLP 1.11 or newer is required. Found $tlp_version."

systemctl cat tlp.service >/dev/null
for unit in power-profiles-daemon.service tuned.service tuned-ppd.service; do
    if systemctl is-active --quiet "$unit"; then
        die "Stop $unit before enabling TLP."
    fi
done

/usr/bin/python3 -I ./honor-apu-profile status >/dev/null

install -Dm644 -o root -g root 90-honor-power-manager.conf /etc/tlp.d/90-honor-power-manager.conf
install -Dm755 -o root -g root honor-apu-profile /usr/local/libexec/honor-apu-profile
install -Dm644 -o root -g root honor-apu-profile.path /etc/systemd/system/honor-apu-profile.path
install -Dm644 -o root -g root honor-apu-profile.service /etc/systemd/system/honor-apu-profile.service

systemctl daemon-reload
systemctl enable --now tlp.service
tlp start
systemctl enable --now honor-apu-profile.path honor-apu-profile.service
