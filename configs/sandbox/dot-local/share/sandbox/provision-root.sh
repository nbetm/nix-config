#!/usr/bin/env bash
#
# Description: Provision the sandbox base image as root
#
# Layered bakes rerun this on the previous image. Keep every step idempotent.
#
# Set options:
#   e: Stop script if command fails
#   u: Stop script if unset variable is referenced
#   o pipefail: If any command in a pipeline fails it all fails
#
set -euo pipefail

: "${SB_UID:?}" "${SB_GID:?}" "${SB_USER:?}" "${SB_HOME:?}"

jj_version="v0.47.1"
tflint_version="v0.66.0"

export DEBIAN_FRONTEND=noninteractive
codename=$(awk -F= '$1 == "VERSION_CODENAME" { print $2 }' /etc/os-release)

# Base packages
apt-get update
apt-get full-upgrade -y
apt-get install -y --no-install-recommends \
    git curl ca-certificates jq make direnv ripgrep build-essential \
    python3 python3-pip sudo neovim less locales tzdata gnupg \
    bash-completion git-delta shellcheck shfmt unzip ncurses-term poppler-utils \
    rsync stow

# Locale + timezone
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen en_US.UTF-8
update-locale LANG=en_US.UTF-8
ln -sf /usr/share/zoneinfo/Europe/Berlin /etc/localtime
echo "Europe/Berlin" >/etc/timezone
dpkg-reconfigure -f noninteractive tzdata

# Node.js
curl -fsSL https://deb.nodesource.com/setup_24.x | bash -
apt-get install -y nodejs
node -v

# Docker
apt-get remove -y docker.io docker-compose docker-doc podman-docker containerd runc 2>/dev/null || true
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
cat >/etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $codename
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable docker

# GitHub CLI
curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    -o /etc/apt/keyrings/githubcli-archive-keyring.gpg
chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    >/etc/apt/sources.list.d/github-cli.list
apt-get update
apt-get install -y gh

# Terraform
# gpg asks before overwriting the keyring and fails without a terminal
curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --batch --yes --dearmor -o /etc/apt/keyrings/hashicorp-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $codename main" \
    >/etc/apt/sources.list.d/hashicorp.list
apt update
apt install -y terraform

# tflint
case "$(uname -m)" in
    x86_64) tflint_arch=linux_amd64 ;;
    aarch64) tflint_arch=linux_arm64 ;;
    *)
        echo "Error: unsupported arch $(uname -m)" >&2
        exit 1
        ;;
esac
curl -fsSL "https://github.com/terraform-linters/tflint/releases/download/${tflint_version}/tflint_${tflint_arch}.zip" \
    -o /tmp/tflint.zip
unzip -o /tmp/tflint.zip -d /usr/local/bin/
rm /tmp/tflint.zip
tflint --version

# AWS CLI v2
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o /tmp/awscliv2.zip
unzip -q -o /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update --bin-dir /usr/local/bin --install-dir /usr/local/aws-cli
rm -rf /tmp/awscliv2.zip /tmp/aws
aws_current=$(basename "$(readlink -f /usr/local/aws-cli/v2/current)")
find /usr/local/aws-cli/v2 -mindepth 1 -maxdepth 1 \
    ! -name current ! -name "$aws_current" -exec rm -rf {} +
aws --version

# gcloud
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
    -o /etc/apt/keyrings/cloud.google.asc
echo "deb [signed-by=/etc/apt/keyrings/cloud.google.asc] https://packages.cloud.google.com/apt cloud-sdk main" \
    >/etc/apt/sources.list.d/google-cloud-sdk.list
apt-get update
apt-get install -y google-cloud-cli

# jj
case "$(uname -m)" in
    x86_64) jj_arch=x86_64-unknown-linux-musl ;;
    aarch64) jj_arch=aarch64-unknown-linux-musl ;;
    *)
        echo "Error: unsupported arch $(uname -m)" >&2
        exit 1
        ;;
esac
curl -fsSL "https://github.com/jj-vcs/jj/releases/download/${jj_version}/jj-${jj_version}-${jj_arch}.tar.gz" \
    -o /tmp/jj.tar.gz
tar xzf /tmp/jj.tar.gz -C /usr/local/bin/ ./jj
rm /tmp/jj.tar.gz
jj --version

# SSH
apt-get install -y --no-install-recommends openssh-server openssh-client netcat-openbsd
cat >/etc/ssh/sshd_config.d/sandbox.conf <<EOF
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
EOF
systemctl enable ssh

# User
getent group "$SB_USER" >/dev/null || groupadd -g "$SB_GID" "$SB_USER"
mkdir -p "$(dirname "$SB_HOME")"
id -u "$SB_USER" >/dev/null 2>&1 ||
    useradd -u "$SB_UID" -g "$SB_GID" -d "$SB_HOME" -m -s /bin/bash -G sudo,docker "$SB_USER"
echo "$SB_USER ALL=(ALL) NOPASSWD:ALL" >/etc/sudoers.d/"$SB_USER"
chmod 440 /etc/sudoers.d/"$SB_USER"

# uv dirs off the workspace
mkdir -p /opt/venv /opt/uv-cache
chown "$SB_UID:$SB_GID" /opt/venv /opt/uv-cache

# Pre-create so binds and pushes don't create these as root
sudo -u "$SB_USER" mkdir -p \
    "$SB_HOME/.claude" \
    "$SB_HOME/.config/gh" \
    "$SB_HOME/.config/jj" \
    "$SB_HOME/.config/sandbox" \
    "$SB_HOME/.claude/auth" \
    "$SB_HOME/.agents" \
    "$SB_HOME/.pi/agent/sessions" \
    "$SB_HOME/.aws" \
    "$SB_HOME/.ssh"
chmod 700 "$SB_HOME/.ssh"

# Cleanup
apt-get autoremove --purge -y
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /root/.cache
truncate -s 0 /etc/machine-id
