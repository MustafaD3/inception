#!/bin/bash
# sudo yetkin yoksa önce terminalde elle çalıştır:
# su -
# apt update
# apt install -y sudo
# usermod -aG sudo inception
# reboot

sudo apt update
sudo apt install -y git make curl ca-certificates openssl

sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "$VERSION_CODENAME")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo docker version
sudo docker compose version

echo "127.0.0.1 mdalkili.42.fr" | sudo tee -a /etc/hosts
getent hosts mdalkili.42.fr

cd ~
git clone "$1" inception
cd ~/inception
make setup
nano srcs/.env
make
make ps
make logs

# cat secrets/wp_owner_password.txt
