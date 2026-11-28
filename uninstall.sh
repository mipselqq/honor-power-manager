#!/usr/bin/env bash
set -euo pipefail

if [[ $(id -u) != 0 ]]; then
    echo 'Run sudo ./uninstall.sh.' >&2
    exit 1
fi

exec 9>/run/lock/honor-power-manager-install.lock
flock 9

tlp_config=/etc/tlp.d/90-honor-power-manager.conf
state_file=/var/lib/honor-power-manager/tlp-state
helper=/usr/local/libexec/honor-apu-profile
systemd_dir=/etc/systemd/system
if [[ ! -f $state_file && ! -e $tlp_config && ! -e $helper &&
      ! -e $systemd_dir/honor-apu-profile.path && ! -e $systemd_dir/honor-apu-profile.service ]]; then
    echo 'Honor Power Manager is already uninstalled.'
    exit 0
fi

if [[ -f $state_file ]]; then
    mapfile -t state < "$state_file"
    if [[ ${#state[@]} != 2 ||
          ! ${state[0]} =~ ^(enabled|enabled-runtime|disabled)$ ||
          ! ${state[1]} =~ ^(active|inactive)$ ]]; then
        echo "Invalid TLP service snapshot: $state_file" >&2
        exit 1
    fi
fi

for unit in honor-apu-profile.path honor-apu-profile.service; do
    if [[ -e $systemd_dir/$unit ]]; then
        systemctl disable --now "$unit"
    fi
done

firmware_reset=0
if [[ -x $helper ]]; then
    "$helper" normal || firmware_reset=$?
fi

if [[ -f $state_file ]]; then
    tlp_load_state=$(systemctl show --property=LoadState --value tlp.service)
    if [[ $tlp_load_state != not-found && ${state[1]} == inactive ]]; then
        systemctl stop tlp.service
    fi
fi

rm -f -- "$tlp_config" "$helper" "$systemd_dir/honor-apu-profile.path" "$systemd_dir/honor-apu-profile.service"
systemctl daemon-reload

if [[ -f $state_file ]]; then
    if [[ $tlp_load_state != not-found ]]; then
        case "${state[0]}" in
            enabled) systemctl enable tlp.service ;;
            enabled-runtime)
                systemctl disable tlp.service
                systemctl enable --runtime tlp.service
                ;;
            disabled) systemctl disable tlp.service ;;
        esac
        if [[ ${state[1]} == active ]]; then
            systemctl start tlp.service
            tlp start
        fi
    fi
    rm -- "$state_file"
    rmdir -- "${state_file%/*}"
else
    echo 'No previous TLP service state was recorded. Keeping the current TLP service state.'
    if systemctl is-active --quiet tlp.service; then
        tlp start
    fi
fi

if (( firmware_reset != 0 )); then
    echo 'Uninstalled, but could not reset the HONOR firmware mode. Check Fn+P manually.' >&2
    exit "$firmware_reset"
fi

echo 'Honor Power Manager uninstalled.'
