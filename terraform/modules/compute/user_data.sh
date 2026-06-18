#!/bin/bash
set -eux

export DEBIAN_FRONTEND=noninteractive

# Refresh package index and install dependencies
apt-get update -y
apt-get install -y wireguard unzip curl

# Install AWS CLI v2 (Ubuntu doesn't ship it by default)
if ! command -v aws >/dev/null 2>&1; then
  curl -sS "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
  unzip -q /tmp/awscliv2.zip -d /tmp
  /tmp/aws/install
fi

# Detect the primary outbound interface (e.g. ens5, eth0, enX0)
PRIMARY_IFACE=$(ip -4 route ls default | awk '{print $5; exit}')

# Detect the public IPv4 of this instance via IMDSv2
TOKEN=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
PUBLIC_IP=$(curl -sS -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/public-ipv4)

# Tunnel addressing
SERVER_IP="10.16.16.1/24"
CLIENT_IP="10.16.16.2/32"

# Generate keys
SERVER_PRIVATE_KEY=$(wg genkey)
SERVER_PUBLIC_KEY=$(echo "$SERVER_PRIVATE_KEY" | wg pubkey)
CLIENT_PRIVATE_KEY=$(wg genkey)
CLIENT_PUBLIC_KEY=$(echo "$CLIENT_PRIVATE_KEY" | wg pubkey)

# Server config
cat >/etc/wireguard/wg0.conf <<EOF
[Interface]
Address = $SERVER_IP
ListenPort = 51820
PrivateKey = $SERVER_PRIVATE_KEY

PostUp = iptables -t nat -A POSTROUTING -o $PRIMARY_IFACE -j MASQUERADE
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT
PostUp = iptables -A FORWARD -o wg0 -j ACCEPT
PostDown = iptables -t nat -D POSTROUTING -o $PRIMARY_IFACE -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT
PostDown = iptables -D FORWARD -o wg0 -j ACCEPT

[Peer]
PublicKey = $CLIENT_PUBLIC_KEY
AllowedIPs = $CLIENT_IP
EOF

# Client config
cat >/home/ubuntu/wg-client.conf <<EOF
[Interface]
Address = $CLIENT_IP
PrivateKey = $CLIENT_PRIVATE_KEY
DNS = 1.1.1.1, 1.0.0.1

[Peer]
PublicKey = $SERVER_PUBLIC_KEY
Endpoint = $PUBLIC_IP:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
EOF

chmod 600 /etc/wireguard/wg0.conf
chmod 600 /home/ubuntu/wg-client.conf
chown ubuntu:ubuntu /home/ubuntu/wg-client.conf

# Enable IP forwarding (idempotent)
sed -i 's/^#\?net.ipv4.ip_forward.*/net.ipv4.ip_forward=1/' /etc/sysctl.conf
grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf || echo 'net.ipv4.ip_forward=1' >>/etc/sysctl.conf
sysctl -p

# Bring up WireGuard
systemctl enable wg-quick@wg0
systemctl start wg-quick@wg0

# Upload client config to S3
aws s3 cp /home/ubuntu/wg-client.conf "s3://${bucket_name}/wg-client.conf" \
  --sse AES256
