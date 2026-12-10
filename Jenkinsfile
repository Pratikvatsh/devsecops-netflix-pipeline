// DevSecOps pipeline for the Netflix clone.
// Jenkins needs: JDK tool 'jdk17', NodeJS tool 'node20', SonarQube scanner tool 'sonar-scanner',
// SonarQube server 'sonar-server', OWASP Dependency-Check tool 'DP-Check', and these credentials:
//   Sonar-token (secret text), docker (Docker Hub username/password),
//   tmdb-api-key (secret text), k8s (kubeconfig file).
pipeline {
    agent any

    tools {
        jdk 'jdk17'
        nodejs 'node20'
    }

    parameters {
        string(name: 'GIT_URL', defaultValue: 'https://github.com/Pratikvatsh/devsecops-netflix-pipeline.git', description: 'Repository to build')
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
                git branch: 'main', url: "${params.GIT_URL}"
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
                script {
                    waitForQualityGate abortPipeline: false, credentialsId: 'Sonar-token'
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
                sh 'trivy fs --scanners vuln,secret,misconfig . > trivyfs.txt'
            }
        }

        stage('Docker build and push') {
            steps {
                withCredentials([string(credentialsId: 'tmdb-api-key', variable: 'TMDB_KEY')]) {
                    script {
                        withDockerRegistry(credentialsId: 'docker', toolName: 'docker') {
                            sh 'docker build --build-arg TMDB_V3_API_KEY="$TMDB_KEY" -t "$IMAGE:$BUILD_NUMBER" -t "$IMAGE:latest" .'
                            sh 'docker push "$IMAGE:$BUILD_NUMBER"'
                            sh 'docker push "$IMAGE:latest"'
                        }
                    }
                }
            }
        }

        stage('Trivy image scan') {
            steps {
                sh 'trivy image "$IMAGE:$BUILD_NUMBER" > trivyimage.txt'
            }
        }

        stage('Deploy to container') {
            steps {
                // replace the previous run's container so port 8081 is free
                sh 'docker rm -f netflix || true'
                sh 'docker run -d --name netflix -p 8081:80 "$IMAGE:$BUILD_NUMBER"'
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                dir('Kubernetes') {
                    withKubeConfig(credentialsId: 'k8s') {
                        sh 'kubectl apply -f deployment.yml'
                        sh 'kubectl apply -f service.yml'
                        sh 'kubectl set image deployment/netflix-app netflix-app="$IMAGE:$BUILD_NUMBER"'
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
                    emailext attachLog: true,
                        subject: "${env.JOB_NAME} #${env.BUILD_NUMBER}: ${currentBuild.currentResult}",
                        body: "Project: ${env.JOB_NAME}<br/>Build: ${env.BUILD_NUMBER}<br/>URL: ${env.BUILD_URL}<br/>",
                        to: params.NOTIFY_EMAIL,
                        attachmentsPattern: 'trivyfs.txt,trivyimage.txt'
                }
            }
        }
    }
}
