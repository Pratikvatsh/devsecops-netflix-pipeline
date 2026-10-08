#!/usr/bin/env bash
set -e

echo "=== Updating System Packages ==="
sudo apt-get update -y && sudo apt-get upgrade -y

echo "=== Installing Docker ==="
sudo apt-get install -y docker.io
sudo usermod -aG docker $USER
sudo chmod 777 /var/run/docker.sock || true
sudo systemctl enable docker
sudo systemctl start docker

echo "=== Installing Java (OpenJDK 17) ==="
sudo apt-get install -y fontconfig openjdk-17-jre
java -version

echo "=== Installing Jenkins ==="
sudo wget -O /usr/share/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key
echo deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/ | sudo tee /etc/apt/sources.list.d/jenkins.list > /dev/null
sudo apt-get update -y
sudo apt-get install -y jenkins
sudo systemctl start jenkins
sudo systemctl enable jenkins

echo "=== Installing Trivy ==="
sudo apt-get install -y wget apt-transport-https gnupg lsb-release
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo apt-key add -
echo deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main | sudo tee -a /etc/apt/sources.list.d/trivy.list
sudo apt-get update -y
sudo apt-get install -y trivy

echo "=== Starting SonarQube Container ==="
docker run -d --name sonar -p 9000:9000 sonarqube:lts-community

echo "=== Setup Completed Successfully! ==="
echo "Jenkins running on port 8080"
echo "SonarQube running on port 9000"
