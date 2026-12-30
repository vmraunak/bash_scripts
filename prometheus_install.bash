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
if [[ -e prometheus ]]; then
    echo "Error: prometheus directory already exists." >&2
    exit 1
fi

ARCHIVE="${dir}/prometheus-3.13.7.linux-amd64.tar.gz"
EXTRACTED_DIR="${dir}/prometheus-3.13.7.linux-amd64"

# Download Prometheus

cd "$dir"
/usr/bin/wget https://github.com/prometheus/prometheus/releases/download/v3.13.7/prometheus-3.13.7.linux-amd64.tar.gz

# Extract archive
/usr/bin/tar -xzf "$ARCHIVE"

# Remove downloaded archive
rm -f "$ARCHIVE"

# Rename extracted directory
mv "${EXTRACTED_DIR}" prometheus

echo "Prometheus installed successfully in ${dir}/prometheus"

# Creating user : prometheus

USERNAME="prometheus"

if id "$USERNAME" &>/dev/null ; then
    echo "User $USERNAME already exists."
else
    useradd --system --no-create-home --shell /usr/sbin/nologin "$USERNAME"
    echo "User $USERNAME is created successfully."
fi

# Changing directory permissions

chown -R root:${USERNAME} ${dir}/prometheus
chmod -R 770 ${dir}/prometheus

# Creating service file for prometheus

cat > /etc/systemd/system/prometheus.service <<EOF
[Unit]
Description=Prometheus Monitoring
Wants=network-online.target
After=network-online.target

[Service]
User=${USERNAME}
Group=${USERNAME}
Type=simple
ExecStart=${dir}/prometheus/prometheus \
  --config.file=${dir}/prometheus/prometheus.yml \
  --storage.tsdb.path=${dir}/prometheus/data \
  --web.listen-address=:9091

Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd and start prometheus services

/usr/bin/systemctl daemon-reload
/usr/bin/systemctl enable prometheus --now

echo "Prometheus Services Started Sccessfully and running on port 9091"
