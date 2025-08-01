#!/bin/bash

set -e

# Trap signals
trap '' TERM HUP INT

VERBOSE=false
HOSTNAME=""
IP=""
ENTRY_NAME=""
ENTRY_IP=""

log() {
    [[ "$VERBOSE" == true ]] && echo "$1"
}

log_change() {
    logger "$1"
    log "$1"
}

# Parse args
while [[ $# -gt 0 ]]; do
    case "$1" in
        -verbose)
            VERBOSE=true
            shift ;;
        -name)
            HOSTNAME="$2"
            shift 2 ;;
        -ip)
            IP="$2"
            shift 2 ;;
        -hostentry)
            ENTRY_NAME="$2"
            ENTRY_IP="$3"
            shift 3 ;;
        *)
            echo "Unknown option: $1"
            exit 1 ;;
    esac
done


if [[ -n "$HOSTNAME" ]]; then
    CURRENT_NAME=$(hostname)
    if [[ "$CURRENT_NAME" != "$HOSTNAME" ]]; then
        echo "$HOSTNAME" > /etc/hostname
        hostnamectl set-hostname "$HOSTNAME"
        sed -i "/127.0.1.1/c\127.0.1.1\t$HOSTNAME" /etc/hosts
        log_change "Hostname changed from $CURRENT_NAME to $HOSTNAME"
    else
        log "Hostname already set to $HOSTNAME"
    fi
fi


if [[ -n "$IP" ]]; then
    CURRENT_IP=$(hostname -I | awk '{print $1}')
    if [[ "$CURRENT_IP" != "$IP" ]]; then
        IFACE=$(ip -o -4 route show to default | awk '{print $5}')
        # Backup and update netplan
        cp /etc/netplan/*.yaml /etc/netplan/backup.yaml
        cat <<EOF > /etc/netplan/01-netcfg.yaml
network:
  version: 2
  renderer: networkd
  ethernets:
    $IFACE:
      dhcp4: no
      addresses: [$IP/24]
EOF
        netplan apply
        sed -i "/$HOSTNAME/d" /etc/hosts
        echo "$IP $HOSTNAME" >> /etc/hosts
        log_change "IP address changed to $IP on $IFACE"
    else
        log "IP already set to $IP"
    fi
fi


if [[ -n "$ENTRY_NAME" && -n "$ENTRY_IP" ]]; then
    if ! grep -q "$ENTRY_NAME" /etc/hosts || ! grep -q "$ENTRY_IP" /etc/hosts; then
        sed -i "/$ENTRY_NAME/d" /etc/hosts
        echo "$ENTRY_IP $ENTRY_NAME" >> /etc/hosts
        log_change "Host entry updated: $ENTRY_NAME $ENTRY_IP"
    else
        log "Host entry $ENTRY_NAME $ENTRY_IP already exists"
    fi
fi
