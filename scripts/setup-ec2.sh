#!/usr/bin/env bash
# Installs Docker, Jenkins, Trivy and a SonarQube container on a fresh Ubuntu 22.04+ EC2 instance.
set -euo pipefail

echo "=== Updating system packages ==="
sudo apt-get update -y && sudo apt-get upgrade -y
sudo apt-get install -y wget gnupg lsb-release apt-transport-https ca-certificates

echo "=== Installing Docker ==="
sudo apt-get install -y docker.io
sudo systemctl enable --now docker
# Group membership gives docker access without opening the socket to every user (no chmod 777).
sudo usermod -aG docker "$USER"

echo "=== Installing Java (OpenJDK 17) ==="
sudo apt-get install -y fontconfig openjdk-17-jre
java -version

echo "=== Installing Jenkins ==="
sudo wget -qO /usr/share/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key
echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  | sudo tee /etc/apt/sources.list.d/jenkins.list > /dev/null
sudo apt-get update -y
sudo apt-get install -y jenkins
sudo usermod -aG docker jenkins
sudo systemctl enable --now jenkins
sudo systemctl restart jenkins

echo "=== Installing Trivy ==="
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key \
  | gpg --dearmor | sudo tee /usr/share/keyrings/trivy.gpg > /dev/null
echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" \
  | sudo tee /etc/apt/sources.list.d/trivy.list > /dev/null
sudo apt-get update -y
sudo apt-get install -y trivy

echo "=== Starting SonarQube container ==="
sudo docker rm -f sonar 2>/dev/null || true
sudo docker run -d --name sonar --restart unless-stopped -p 9000:9000 sonarqube:lts-community

echo "=== Setup complete ==="
echo "Jenkins:   http://<server-ip>:8080  (first password: sudo cat /var/lib/jenkins/secrets/initialAdminPassword)"
echo "SonarQube: http://<server-ip>:9000  (default login admin/admin, change it on first sign-in)"
echo "Log out and back in so your user picks up the docker group."
