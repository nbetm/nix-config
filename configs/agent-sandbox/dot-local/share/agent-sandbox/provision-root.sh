#!/usr/bin/env bash
#
# Description: Provision the agent-sandbox base image as root
#
# A layered bake runs this script again on the image it built last time.
# Every step has to be safe to repeat.
#
# Set options:
#   e: Stop script if command fails
#   u: Stop script if unset variable is referenced
#   o pipefail: If any command in a pipeline fails it all fails
#
set -euo pipefail

: "${SANDBOX_UID:?}" "${SANDBOX_GID:?}" "${SANDBOX_USER:?}" "${SANDBOX_GROUP:?}" "${SANDBOX_HOME:?}"

JJ_VERSION="v0.47.1"
TFLINT_VERSION="v0.66.0"

export DEBIAN_FRONTEND=noninteractive
CODENAME=$(awk -F= '$1 == "VERSION_CODENAME" { print $2 }' /etc/os-release)

# Base packages
apt-get update
apt-get full-upgrade -y
apt-get install -y --no-install-recommends \
    git curl ca-certificates jq make direnv ripgrep build-essential \
    python3 python3-pip sudo neovim less locales tzdata gnupg \
    bash-completion git-delta shellcheck shfmt unzip ncurses-term poppler-utils \
    rsync

# Locale + timezone (mirror nixos-common.nix)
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
Suites: $CODENAME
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
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $CODENAME main" \
    >/etc/apt/sources.list.d/hashicorp.list
apt update
apt install -y terraform

# tflint (pinned, arch-mapped GitHub release)
case "$(uname -m)" in
    x86_64) TFLINT_ARCH=linux_amd64 ;;
    aarch64) TFLINT_ARCH=linux_arm64 ;;
    *)
        echo "Error: unsupported arch $(uname -m)" >&2
        exit 1
        ;;
esac
curl -fsSL "https://github.com/terraform-linters/tflint/releases/download/${TFLINT_VERSION}/tflint_${TFLINT_ARCH}.zip" \
    -o /tmp/tflint.zip
unzip -o /tmp/tflint.zip -d /usr/local/bin/
rm /tmp/tflint.zip
tflint --version

# AWS CLI v2
curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" -o /tmp/awscliv2.zip
unzip -q -o /tmp/awscliv2.zip -d /tmp
# The installer refuses an existing install without --update. It also leaves
# each old version's directory behind.
/tmp/aws/install --update --bin-dir /usr/local/bin --install-dir /usr/local/aws-cli
rm -rf /tmp/awscliv2.zip /tmp/aws
AWS_CURRENT=$(basename "$(readlink -f /usr/local/aws-cli/v2/current)")
find /usr/local/aws-cli/v2 -mindepth 1 -maxdepth 1 \
    ! -name current ! -name "$AWS_CURRENT" -exec rm -rf {} +
aws --version

# gcloud
curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
    -o /etc/apt/keyrings/cloud.google.asc
echo "deb [signed-by=/etc/apt/keyrings/cloud.google.asc] https://packages.cloud.google.com/apt cloud-sdk main" \
    >/etc/apt/sources.list.d/google-cloud-sdk.list
apt-get update
apt-get install -y google-cloud-cli

# jj (pinned, arch-mapped GitHub release)
case "$(uname -m)" in
    x86_64) JJ_ARCH=x86_64-unknown-linux-musl ;;
    aarch64) JJ_ARCH=aarch64-unknown-linux-musl ;;
    *)
        echo "Error: unsupported arch $(uname -m)" >&2
        exit 1
        ;;
esac
curl -fsSL "https://github.com/jj-vcs/jj/releases/download/${JJ_VERSION}/jj-${JJ_VERSION}-${JJ_ARCH}.tar.gz" \
    -o /tmp/jj.tar.gz
tar xzf /tmp/jj.tar.gz -C /usr/local/bin/ ./jj
rm /tmp/jj.tar.gz
jj --version

# User matching host identity (nbetm:nbetm, 1000:1000)
getent group "$SANDBOX_GROUP" >/dev/null || groupadd -g "$SANDBOX_GID" "$SANDBOX_GROUP"
mkdir -p "$(dirname "$SANDBOX_HOME")"
id -u "$SANDBOX_USER" >/dev/null 2>&1 ||
    useradd -u "$SANDBOX_UID" -g "$SANDBOX_GID" -d "$SANDBOX_HOME" -m -s /bin/bash -G sudo,docker "$SANDBOX_USER"
echo "$SANDBOX_USER ALL=(ALL) NOPASSWD:ALL" >/etc/sudoers.d/"$SANDBOX_USER"
chmod 440 /etc/sudoers.d/"$SANDBOX_USER"

# uv dirs off the workspace
mkdir -p /opt/venv /opt/uv-cache
chown "$SANDBOX_UID:$SANDBOX_GID" /opt/venv /opt/uv-cache

# Pre-create config dirs so create-time mounts/copies land with correct ownership
sudo -u "$SANDBOX_USER" mkdir -p \
    "$SANDBOX_HOME/.claude" \
    "$SANDBOX_HOME/.config/gh" \
    "$SANDBOX_HOME/.config/jj" \
    "$SANDBOX_HOME/.config/agent-sandbox" \
    "$SANDBOX_HOME/.claude/auth" \
    "$SANDBOX_HOME/.aws"

# Cleanup
apt-get autoremove --purge -y
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/* /root/.cache
truncate -s 0 /etc/machine-id
