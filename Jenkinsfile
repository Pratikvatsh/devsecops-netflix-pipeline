// DevSecOps pipeline for the Netflix clone.
// Jenkins needs: JDK tool 'jdk17', NodeJS tool 'node20', SonarQube scanner tool 'sonar-scanner',
// SonarQube server 'sonar-server', OWASP Dependency-Check tool 'DP-Check', and these credentials:
//   Sonar-token (secret text), docker (Docker Hub username/password),
//   tmdb-read-token (secret text for the local container), k8s (kubeconfig file).
pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
    }

    tools {
        jdk 'jdk17'
        nodejs 'node20'
    }

    parameters {
        string(name: 'DOCKERHUB_USER', defaultValue: 'pratikvatsh', description: 'Docker Hub account the image is pushed to')
        string(name: 'NOTIFY_EMAIL', defaultValue: '', description: 'Address for the build report (leave empty to skip)')
    }

    environment {
        SCANNER_HOME = tool 'sonar-scanner'
        IMAGE = "${params.DOCKERHUB_USER}/netflix"
    }

    stages {
        stage('Clean workspace') {
            steps {
                cleanWs()
            }
        }

        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('SonarQube analysis') {
            steps {
                withSonarQubeEnv('sonar-server') {
                    // project key and sources come from sonar-project.properties
                    sh '$SCANNER_HOME/bin/sonar-scanner'
                }
            }
        }

        stage('Quality gate') {
            steps {
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true, credentialsId: 'Sonar-token'
                }
            }
        }

        stage('Install dependencies') {
            steps {
                sh 'yarn install --frozen-lockfile'
            }
        }

        stage('OWASP dependency check') {
            steps {
                dependencyCheck additionalArguments: '--scan ./ --disableYarnAudit --disableNodeAudit', odcInstallation: 'DP-Check'
                dependencyCheckPublisher pattern: '**/dependency-check-report.xml'
            }
        }

        stage('Trivy filesystem scan') {
            steps {
                sh 'trivy fs --scanners vuln,misconfig . > trivyfs.txt'
                sh 'trivy fs --scanners secret --exit-code 1 .'
            }
        }

        stage('Build candidate') {
            steps {
                sh 'docker build --pull -t "$IMAGE:$BUILD_NUMBER" .'
                sh 'bash scripts/test-container.sh "$IMAGE:$BUILD_NUMBER"'
            }
        }

        stage('Trivy image gate') {
            steps {
                sh 'trivy image --image-src docker --scanners vuln --ignore-unfixed --severity HIGH,CRITICAL --exit-code 1 "$IMAGE:$BUILD_NUMBER" > trivyimage.txt'
            }
        }

        stage('Publish checked image') {
            steps {
                script {
                    withDockerRegistry(credentialsId: 'docker', toolName: 'docker') {
                        sh 'docker push "$IMAGE:$BUILD_NUMBER"'
                        sh 'docker tag "$IMAGE:$BUILD_NUMBER" "$IMAGE:latest"'
                        sh 'docker push "$IMAGE:latest"'
                    }
                }
            }
        }

        stage('Deploy to container') {
            steps {
                withCredentials([string(credentialsId: 'tmdb-read-token', variable: 'TMDB_READ_TOKEN')]) {
                    sh 'docker rm -f netflix || true'
                    sh 'docker run -d --name netflix -e TMDB_READ_TOKEN -p 8081:80 "$IMAGE:$BUILD_NUMBER"'
                }
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                dir('Kubernetes') {
                    withKubeConfig(credentialsId: 'k8s') {
                        sh 'kubectl set image -f deployment.yml --local netflix-app="$IMAGE:$BUILD_NUMBER" -o yaml > candidate.yaml'
                        sh 'kubectl apply -f candidate.yaml'
                        sh 'kubectl apply -f service.yml'
                        sh 'kubectl rollout status deployment/netflix-app --timeout=120s'
                    }
                }
            }
        }
    }

    post {
        always {
            archiveArtifacts artifacts: 'trivyfs.txt,trivyimage.txt', allowEmptyArchive: true
            script {
                if (params.NOTIFY_EMAIL?.trim()) {
                    emailext attachLog: false,
                        subject: "${env.JOB_NAME} #${env.BUILD_NUMBER}: ${currentBuild.currentResult}",
                        body: "Project: ${env.JOB_NAME}<br/>Build: ${env.BUILD_NUMBER}<br/>URL: ${env.BUILD_URL}<br/>",
                        to: params.NOTIFY_EMAIL,
                        attachmentsPattern: 'trivyfs.txt,trivyimage.txt'
                }
            }
        }
    }
}
