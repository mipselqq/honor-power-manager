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

exec 9>/run/lock/honor-power-manager-install.lock
flock 9

tlp_config=/etc/tlp.d/90-honor-power-manager.conf
state_file=/var/lib/honor-power-manager/tlp-state
# Keep the first snapshot. An older install has no record of the original state.
if [[ ! -f $state_file && ! -e $tlp_config ]]; then
    enabled=$(systemctl is-enabled tlp.service || true)
    active=$(systemctl is-active tlp.service || true)
    case "$enabled" in
        enabled|enabled-runtime|disabled) ;;
        *) die "Cannot install with TLP service enablement: $enabled." ;;
    esac
    case "$active" in
        active|inactive) ;;
        *) die "Cannot install with TLP service state: $active." ;;
    esac
    install -d -m700 -o root -g root "${state_file%/*}"
    snapshot=$(mktemp "$state_file.XXXXXX")
    trap 'rm -f -- "$snapshot"' EXIT
    printf '%s\n' "$enabled" "$active" > "$snapshot"
    mv -- "$snapshot" "$state_file"
    trap - EXIT
fi

install -Dm644 -o root -g root 90-honor-power-manager.conf "$tlp_config"
install -Dm755 -o root -g root honor-apu-profile /usr/local/libexec/honor-apu-profile
install -Dm644 -o root -g root honor-apu-profile.path /etc/systemd/system/honor-apu-profile.path
install -Dm644 -o root -g root honor-apu-profile.service /etc/systemd/system/honor-apu-profile.service

systemctl daemon-reload
systemctl enable --now tlp.service
tlp start
# Recreate enablement links so installations from older versions migrate too.
systemctl reenable honor-apu-profile.path honor-apu-profile.service
systemctl start honor-apu-profile.path honor-apu-profile.service
