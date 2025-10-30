#!/bin/bash
# RHEL 9 setup script:
# 1. Configure SSH
# 2. Create user with SSH key and sudo privileges (NOPASSWD)
# 3. Change hostname
# 4. Install Java, Maven, AWS CLI v2, kubectl, Helm, Git, and Podman (Docker replacement)

set -e

# --------------------------------------------------------------------------
# === CONFIGURATION VARIABLES ===
USERNAME=""
SSH_KEY=""
HOSTNAME=""

# --------------------------------------------------------------------------
# === VALIDATION ===
if [ -z "$SSH_KEY" ]; then
  echo "❌ ERROR: SSH public key not provided."
  exit 1
fi

# --------------------------------------------------------------------------
echo "=== Step 1: Enabling SSH password authentication ==="
sudo cp /etc/ssh/sshd_config /etc/ssh/sshd_config.bak_$(date +%F_%T)
sudo sed -i 's/^#\?PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config
sudo sed -i 's/^#\?ChallengeResponseAuthentication.*/ChallengeResponseAuthentication no/' /etc/ssh/sshd_config
if ! grep -q "^UsePAM yes" /etc/ssh/sshd_config; then
  echo "UsePAM yes" | sudo tee -a /etc/ssh/sshd_config > /dev/null
fi
sudo systemctl restart sshd
sudo systemctl enable sshd
echo "✅ SSH password authentication enabled."

# --------------------------------------------------------------------------
echo "=== Step 2: Changing hostname to '${HOSTNAME}' ==="
sudo hostnamectl set-hostname "${HOSTNAME}"
echo "127.0.0.1   ${HOSTNAME}" | sudo tee -a /etc/hosts > /dev/null
echo "✅ Hostname changed to '${HOSTNAME}'."

# --------------------------------------------------------------------------
echo "=== Step 3: Creating user '${USERNAME}' and adding SSH key ==="
if id "${USERNAME}" &>/dev/null; then
  echo "User '${USERNAME}' already exists."
else
  sudo useradd -m -s /bin/bash "${USERNAME}"
  echo "✅ User '${USERNAME}' created."
fi

sudo mkdir -p /home/${USERNAME}/.ssh
echo "${SSH_KEY}" | sudo tee /home/${USERNAME}/.ssh/authorized_keys > /dev/null
sudo chown -R ${USERNAME}:${USERNAME} /home/${USERNAME}/.ssh
sudo chmod 700 /home/${USERNAME}/.ssh
sudo chmod 600 /home/${USERNAME}/.ssh/authorized_keys
echo "✅ SSH key added for user '${USERNAME}'."

# --------------------------------------------------------------------------
echo "=== Step 4: Granting passwordless sudo to '${USERNAME}' ==="
sudo usermod -aG wheel ${USERNAME}
SUDO_FILE="/etc/sudoers.d/${USERNAME}"
if [ ! -f "$SUDO_FILE" ]; then
  echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" | sudo tee "$SUDO_FILE" > /dev/null
  sudo chmod 440 "$SUDO_FILE"
  echo "✅ User '${USERNAME}' granted passwordless sudo."
else
  echo "User '${USERNAME}' already has sudo privileges."
fi

# --------------------------------------------------------------------------
echo "=== Step 5: Installing system dependencies ==="
sudo dnf update -y
sudo dnf install -y curl unzip tar gzip git dnf-plugins-core

# --------------------------------------------------------------------------
echo "=== Step 6: Installing Java 21 (OpenJDK) ==="
sudo dnf install -y java-21-openjdk
java -version

# --------------------------------------------------------------------------
echo "=== Step 7: Installing Apache Maven ==="
sudo dnf install -y maven
mvn -version
echo "✅ Maven installed successfully."

# --------------------------------------------------------------------------
echo "=== Step 8: Installing AWS CLI v2 ==="
cd /tmp
curl -s "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip -q -o awscliv2.zip
sudo ./aws/install --update
aws --version
rm -rf /tmp/aws /tmp/awscliv2.zip
echo "✅ AWS CLI v2 installed successfully."

# --------------------------------------------------------------------------
echo "=== Step 9: Installing kubectl (v1.31.1) ==="
cd /tmp
curl -LO "https://dl.k8s.io/release/v1.31.1/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
kubectl version --client
rm -f /tmp/kubectl
echo "✅ kubectl installed successfully."

# --------------------------------------------------------------------------
echo "=== Step 10: Enabling EPEL repository and installing Helm ==="
sudo dnf install -y https://dl.fedoraproject.org/pub/epel/epel-release-latest-9.noarch.rpm
sudo dnf install -y helm
helm version
echo "✅ Helm installed successfully."

# --------------------------------------------------------------------------
echo "=== Step 11: Installing Podman (Docker replacement) ==="
sudo dnf remove -y docker-ce docker-ce-cli containerd.io docker-compose-plugin || true
sudo dnf install -y podman podman-docker
sudo systemctl enable --now podman.socket
sudo systemctl restart podman.socket
sudo usermod -aG wheel ${USERNAME}
podman --version
docker --version
echo "✅ Podman installed and 'docker' command now maps to Podman."

# --------------------------------------------------------------------------
echo "=== Step 12: Cleaning up ==="
sudo dnf clean all

# --------------------------------------------------------------------------
echo "=== ✅ Installation Summary ==="
echo "User      : ${USERNAME}"
echo "Hostname  : ${HOSTNAME}"
echo "Java      : $(java -version 2>&1 | head -n 1)"
echo "Maven     : $(mvn -version 2>&1 | head -n 1)"
echo "AWS CLI   : $(aws --version)"
echo "kubectl   : $(kubectl version --client --short)"
echo "Helm      : $(helm version --short)"
echo "Git       : $(git --version)"
echo "Podman    : $(podman --version)"
echo
echo "🎉 All tools installed successfully and system '${HOSTNAME}' configured for user '${USERNAME}'."
