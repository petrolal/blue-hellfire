#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/containers.nix. Docker's own repo is
# used (not Fedora's podman-docker) to match the real `docker`/`dockerd` the
# NixOS side runs. docker.socket is enabled (not docker.service) so dockerd
# only starts on first use, matching enableOnBoot = false on NixOS.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_docker() {
  if ! marker_done docker-repo; then
    sudo dnf config-manager addrepo --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
    mark_done docker-repo
  fi
  dnf_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

  sudo systemctl enable --now docker.socket
  sudo systemctl disable docker.service 2>/dev/null || true

  sudo usermod -aG docker "$USER"
  log "added $USER to the docker group -- log out/in (or 'newgrp docker') for it to apply"
}

install_kubectl() {
  if ! marker_done kubernetes-repo; then
    sudo tee /etc/yum.repos.d/kubernetes.repo >/dev/null <<'EOF'
[kubernetes]
name=Kubernetes
baseurl=https://pkgs.k8s.io/core:/stable:/v1.33/rpm/
enabled=1
gpgcheck=1
gpgkey=https://pkgs.k8s.io/core:/stable:/v1.33/rpm/repodata/repomd.xml.key
EOF
    mark_done kubernetes-repo
  fi
  dnf_install kubectl
}

install_docker
install_kubectl
log "containers.sh done"
