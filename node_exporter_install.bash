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
if [[ -e node_exporter ]]; then
    echo "Error: prometheus directory already exists." >&2
    exit 1
fi

ARCHIVE="${dir}/node_exporter-1.13.1.linux-amd64.tar.gz"
EXTRACTED_DIR="${dir}/node_exporter-1.13.1.linux-amd64"

# Download Node Exporter

cd "$dir"
/usr/bin/wget https://github.com/prometheus/node_exporter/releases/download/v1.13.1/node_exporter-1.13.1.linux-amd64.tar.gz

# Extract archive
/usr/bin/tar -xzf "$ARCHIVE"

# Remove downloaded archive
rm -f "$ARCHIVE"

# Rename extracted directory
mv "${EXTRACTED_DIR}" node_exporter

echo "Prometheus installed successfully in ${dir}/node_exporter"

# Creating user : prometheus

USERNAME="prometheus"

if id "$USERNAME" &>/dev/null ; then
    echo "User $USERNAME already exists."
else
    useradd --system --no-create-home --shell /usr/sbin/nologin "$USERNAME"
    echo "User $USERNAME is created successfully."
fi

# Changing directory permissions

chown -R root:${USERNAME} ${dir}/node_exporter
chmod -R 770 ${dir}/node_exporter

# Creating service file for Node Exporter

cat > /etc/systemd/system/node_exporter.service <<EOF
[Unit]
Description=Prometheus Monitoring
Wants=network-online.target
After=network-online.target

[Service]
User=prometheus
Group=prometheus
Type=simple
ExecStart=${dir}/node_exporter/node_exporter \
  --web.listen-address=:9092

Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and start prometheus services

/usr/bin/systemctl daemon-reload
/usr/bin/systemctl enable node_exporter --now

echo "Node Exporter Services Started Sccessfully and running on port 9092"
