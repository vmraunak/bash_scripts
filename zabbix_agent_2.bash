#!/usr/bin/env bash

set -euo pipefail

# Capture arguments passed to the script 
ZABBIX_IP="${1:-}"
HOST_NAME=""${2:-}""

validate_inputs() {
    if [[ -z "$ZABBIX_IP" || -z "$HOST_NAME" ]]; then
        echo "Error: Missing required arguments." >&2
        echo "Usage: $0 <ZABBIX_SERVER_IP> <NODE_HOSTNAME>" >&2
        echo "Example: $0 192.168.1.50 node-server-01" >&2
        exit 1
    fi
}


CONFIG_FILE="/etc/zabbix/zabbix_agent2.conf"

root_user_check() {
    if [[ $EUID -ne 0 ]]; then
        echo "Error: This script must be run as root." >&2
        exit 1
    fi
}

OS_check() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
    else
        echo "Error: /etc/os-release missing; cannot determine OS." >&2
        exit 1
    fi
}

zabbix_check() {
    if [[ -f "$CONFIG_FILE" ]]; then
        echo "Zabbix Agent 2 is already installed ($CONFIG_FILE exists)."
        echo "Exiting script."
        exit 0
    else
        echo "Zabbix Agent 2 is not installed. Proceeding..."
    fi
}

prompt_user_input() {
    read -rp "Enter Central Zabbix Server IP/Hostname: " ZABBIX_IP
    read -rp "Enter Hostname for this node: " HOST_NAME

    if [[ -z "$ZABBIX_IP" || -z "$HOST_NAME" ]]; then
        echo "Error: Both Server IP and Hostname are required." >&2
        exit 1
    fi
}

agent_install_alma_linux_10() {
    echo "Installing Zabbix Agent 2 on Enterprise Linux 10 (${ID})..."
    dnf localinstall -y https://repo.zabbix.com/zabbix/7.0/rhel/10/x86_64/zabbix-release-latest-7.0.el10.noarch.rpm || true
    dnf install -y zabbix-agent2 zabbix-agent2-plugin-*
}

agent_install_rocky_linux_9() {
    echo "Installing Zabbix Agent 2 on Enterprise Linux 9 (${ID})..."
    dnf localinstall -y https://repo.zabbix.com/zabbix/7.0/rhel/9/x86_64/zabbix-release-latest-7.0.el9.noarch.rpm
    dnf install -y zabbix-agent2
}

agent_install_rocky_linux_8() {
    echo "Installing Zabbix Agent 2 on Enterprise Linux 8 (${ID})..."
    dnf localinstall -y https://repo.zabbix.com/zabbix/7.0/rhel/8/x86_64/zabbix-release-latest-7.0.el8.noarch.rpm
    dnf install -y zabbix-agent2
}

agent_install_ubuntu_22_04() {
    echo "Installing Zabbix Agent 2 on Ubuntu 22.04 (${ID})..."
    wget -q https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu22.04_all.deb -O /tmp/zabbix-release.deb
    dpkg -i /tmp/zabbix-release.deb
    apt-get update -qq
    apt-get install -y zabbix-agent2
    rm -f /tmp/zabbix-release.deb
}

agent_install_ubuntu_24_04() {
    echo "Installing Zabbix Agent 2 on Ubuntu 24.04 (${ID})..."
    wget -q https://repo.zabbix.com/zabbix/7.0/ubuntu/pool/main/z/zabbix-release/zabbix-release_latest_7.0+ubuntu24.04_all.deb -O /tmp/zabbix-release.deb
    dpkg -i /tmp/zabbix-release.deb
    apt-get update -qq
    apt-get install -y zabbix-agent2
    rm -f /tmp/zabbix-release.deb
}

configure_firewall() {
    if command -v firewall-cmd &>/dev/null && systemctl is-active --quiet firewalld; then
        echo "Configuring firewalld..."
        firewall-cmd --zone=public --add-port=10050/tcp --permanent
        firewall-cmd --reload
    elif command -v ufw &>/dev/null && ufw status | grep -q "Status: active"; then
        echo "Configuring ufw..."
        ufw allow 10050/tcp
    fi
}

agent_install() {
    OS_check

    case "${ID_LIKE:-$ID}" in
        *rhel*|*centos*|*fedora*|*rocky*|*almalinux*)
            case "$VERSION_ID" in
                10*) agent_install_alma_linux_10 ;;
                9*)  agent_install_rocky_linux_9 ;;
                8*)  agent_install_rocky_linux_8 ;;
                *)   echo "Unsupported RHEL-based version: $VERSION_ID" >&2; exit 1 ;;
            esac
            configure_firewall
            ;;
        *debian*|*ubuntu*)
            case "$VERSION_ID" in
                24.04*) agent_install_ubuntu_24_04 ;;
                22.04*) agent_install_ubuntu_22_04 ;;
                *)      echo "Unsupported Debian/Ubuntu version: $VERSION_ID" >&2; exit 1 ;;
            esac
            configure_firewall
            ;;
        *)
            echo "Unsupported distribution: ${ID:-unknown}" >&2
            exit 1
            ;;
    esac
}

zabbix_config_add() {
    if [[ ! -f "$CONFIG_FILE" ]]; then
        echo "Error: Configuration file $CONFIG_FILE not found." >&2
        exit 1
    fi

    # Replace both commented (# Server=...) and uncommented (Server=...) lines
    sed -i "s/^[# ]*Server=.*/Server=${ZABBIX_IP}/" "$CONFIG_FILE"
    sed -i "s/^[# ]*ServerActive=.*/ServerActive=${ZABBIX_IP}/" "$CONFIG_FILE"
    sed -i "s/^[# ]*Hostname=.*/Hostname=${HOST_NAME}/" "$CONFIG_FILE"

    echo "Configuration updated successfully in $CONFIG_FILE."
}

start_and_enable_service() {
    echo "Enabling and starting Zabbix Agent 2 service..."
    systemctl daemon-reload
    systemctl start zabbix-agent2
    systemctl enable zabbix-agent2
    systemctl status zabbix-agent2 --no-pager
}

main() {
    root_user_check
    zabbix_check
    validate_inputs
    agent_install
    zabbix_config_add
    start_and_enable_service
}

main "$@"
