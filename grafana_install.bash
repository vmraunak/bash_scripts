#!/usr/bin/env bash
set -euo pipefail

# Checking for script execution using root user

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Please run this script as root." >&2
    exit 1
fi

if [[ $# -ne 1 ]]; then
    echo "Directory not provided as argument" >&2
    exit 1
fi

dir=$1

if [[ ! -d "$dir" ]]; then
    echo "Error: Target directory does not exist: $dir" >&2
    exit 1
fi

# Prevent accidental overwrite
if [[ -e grafana ]]; then
    echo "Error: prometheus directory already exists." >&2
    exit 1
fi

ARCHIVE="${dir}/grafana_13.4.1_50820429376_linux_amd64.tar.gz"
EXTRACTED_DIR="${dir}/grafana-13.4.1"

# Download Node Exporter

cd "$dir"
/usr/bin/wget https://dl.grafana.com/grafana/release/13.4.1/grafana_13.4.1_50820429376_linux_amd64.tar.gz

# Extract archive
/usr/bin/tar -xzf "$ARCHIVE"

# Remove downloaded archive
rm -f "$ARCHIVE"

# Rename extracted directory
mv "${EXTRACTED_DIR}" grafana

echo "Grafana installed successfully in ${dir}/grafana"

# Creating user : prometheus

USERNAME="prometheus"

if id "$USERNAME" &>/dev/null ; then
    echo "User $USERNAME already exists."
else
    useradd --system --no-create-home --shell /usr/sbin/nologin "$USERNAME"
    echo "User $USERNAME is created successfully."
fi

# Changing directory permissions

chown -R root:${USERNAME} ${dir}/grafana
chmod -R 770 ${dir}/grafana

# Creating service file for Node Exporter

cat > /etc/systemd/system/grafana.service <<EOF
[Unit]
Description=Grafana Server
Wants=network-online.target
After=network-online.target

[Service]
User=prometheus
Type=simple
WorkingDirectory=${dir}/grafana
ExecStart=${dir}/grafana/bin/grafana server \
  --homepath=${dir}/grafana \
  cfg:server.http_port=9093

Restart=always
RestartSec=5
LimitNOFILE=10000

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and start grafana service

/usr/bin/systemctl daemon-reload
/usr/bin/systemctl enable grafana --now

echo "Grafana Service Started Sccessfully and running on port 9093"
