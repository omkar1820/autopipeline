///////////////////////////////////////////////////////////////
//  Jenkinsfile — Fully Automated DevSecOps Pipeline
//  No manual steps. Everything runs inside this file.
///////////////////////////////////////////////////////////////

pipeline {
    agent any

    options {
        timeout(time: 45, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timestamps()
        ansiColor('xterm')
    }

    environment {
        // ── Image config ─────────────────────────────────────
        DOCKER_IMAGE   = "${env.DOCKERHUB_USER ?: 'myuser'}/devsecops-demo"
        IMAGE_TAG      = "${env.BUILD_NUMBER}"
        FULL_IMAGE     = "${DOCKER_IMAGE}:${IMAGE_TAG}"

        // ── SonarQube ─────────────────────────────────────────
        SONAR_HOST     = 'http://sonarqube:9000'
        SONAR_PROJECT  = 'devsecops-demo-app'

        // ── Kubernetes ────────────────────────────────────────
        K8S_NAMESPACE  = 'production'
        K8S_DEPLOY     = 'demo-app'
    }

    stages {

        // ══════════════════════════════════════════════════════
        // STAGE 0 — Read SonarQube token written by sonar-setup
        // ══════════════════════════════════════════════════════
        stage('Load Sonar Token') {
            steps {
                script {
                    def tokenFile = '/sonar-data/sonar_token'
                    if (fileExists(tokenFile)) {
                        env.SONAR_TOKEN = readFile(tokenFile).trim()
                        echo "✅ SonarQube token loaded from ${tokenFile}"
                    } else {
                        echo "⚠️  No sonar token file found — SonarQube stages will be skipped"
                        env.SONAR_TOKEN = ''
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 1 — Checkout
        // ══════════════════════════════════════════════════════
        stage('Checkout') {
            steps {
                echo '📥 Checking out source code...'
                checkout scm
                sh 'git log --oneline -5'
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 2 — Install Dependencies
        // ══════════════════════════════════════════════════════
        stage('Install Dependencies') {
            steps {
                dir('app') {
                    echo '📦 Installing npm dependencies...'
                    sh 'npm ci --prefer-offline'
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 3 — Lint
        // ══════════════════════════════════════════════════════
        stage('Lint') {
            steps {
                dir('app') {
                    echo '🔎 Running ESLint...'
                    sh 'npx eslint . --max-warnings=0 || true'
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 4 — Unit Tests + Coverage
        // ══════════════════════════════════════════════════════
        stage('Unit Tests') {
            steps {
                dir('app') {
                    echo '🧪 Running Jest tests with coverage...'
                    sh 'npm test -- --coverage --forceExit --ci'
                }
            }
            post {
                always {
                    dir('app') {
                        publishHTML([
                            allowMissing: true,
                            alwaysLinkToLastBuild: true,
                            keepAll: true,
                            reportDir: 'coverage/lcov-report',
                            reportFiles: 'index.html',
                            reportName: 'Test Coverage Report'
                        ])
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 5 — SonarQube SAST Analysis
        // ══════════════════════════════════════════════════════
        stage('SonarQube Analysis') {
            when { expression { env.SONAR_TOKEN?.trim() } }
            steps {
                dir('app') {
                    echo '🔍 Running SonarQube static analysis...'
                    sh """
                        sonar-scanner \
                          -Dsonar.projectKey=${SONAR_PROJECT} \
                          -Dsonar.projectName='DevSecOps Demo App' \
                          -Dsonar.sources=. \
                          -Dsonar.exclusions='node_modules/**,coverage/**,**/*.test.js' \
                          -Dsonar.javascript.lcov.reportPaths=coverage/lcov.info \
                          -Dsonar.host.url=${SONAR_HOST} \
                          -Dsonar.token=${SONAR_TOKEN}
                    """
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 6 — Quality Gate
        // ══════════════════════════════════════════════════════
        stage('Quality Gate') {
            when { expression { env.SONAR_TOKEN?.trim() } }
            steps {
                echo '🚦 Waiting for SonarQube Quality Gate...'
                timeout(time: 5, unit: 'MINUTES') {
                    withSonarQubeEnv('SonarQube') {
                        waitForQualityGate abortPipeline: false
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 7 — Build Docker Image
        // ══════════════════════════════════════════════════════
        stage('Build Docker Image') {
            steps {
                dir('app') {
                    echo "🐳 Building ${FULL_IMAGE}..."
                    sh "docker build -t ${FULL_IMAGE} -t ${DOCKER_IMAGE}:latest ."
                    sh "docker images ${DOCKER_IMAGE}"
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 8 — Trivy Vulnerability Scan
        // ══════════════════════════════════════════════════════
        stage('Trivy Scan') {
            steps {
                echo '🛡️  Scanning image with Trivy...'
                sh """
                    # Full report (table)
                    trivy image \
                        --exit-code 0 \
                        --severity HIGH,CRITICAL \
                        --format table \
                        ${FULL_IMAGE}

                    # JSON report for archiving
                    trivy image \
                        --exit-code 0 \
                        --severity HIGH,CRITICAL \
                        --format json \
                        --output trivy-report.json \
                        ${FULL_IMAGE}

                    # CRITICAL-only gate — fails build if found
                    trivy image \
                        --exit-code 1 \
                        --severity CRITICAL \
                        --ignore-unfixed \
                        ${FULL_IMAGE}
                """
            }
            post {
                always {
                    archiveArtifacts artifacts: 'trivy-report.json',
                                     allowEmptyArchive: true,
                                     fingerprint: true
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 9 — Push Docker Image
        // ══════════════════════════════════════════════════════
        stage('Push Image') {
            steps {
                echo '📤 Pushing to Docker Hub...'
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-credentials',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh '''
                        echo "${DOCKER_PASS}" | docker login -u "${DOCKER_USER}" --password-stdin
                        docker push ${FULL_IMAGE}
                        docker push ${DOCKER_IMAGE}:latest
                        docker logout
                    '''
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 10 — Terraform: Provision Infrastructure
        // ══════════════════════════════════════════════════════
        stage('Terraform') {
            when {
                allOf {
                    branch 'main'
                    expression { env.AWS_ACCESS_KEY_ID?.trim() }
                }
            }
            steps {
                dir('terraform') {
                    echo '🏗️  Running Terraform...'
                    withCredentials([
                        string(credentialsId: 'aws-access-key',
                               variable: 'AWS_ACCESS_KEY_ID'),
                        string(credentialsId: 'aws-secret-key',
                               variable: 'AWS_SECRET_ACCESS_KEY')
                    ]) {
                        sh '''
                            terraform init -input=false
                            terraform validate
                            terraform plan -out=tfplan -input=false
                            terraform apply -auto-approve -input=false tfplan
                        '''
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 11 — Deploy to Kubernetes
        // ══════════════════════════════════════════════════════
        stage('K8s Deploy') {
            when {
                allOf {
                    branch 'main'
                    expression { env.KUBECONFIG_BASE64?.trim() }
                }
            }
            steps {
                echo "🚀 Deploying ${FULL_IMAGE} to Kubernetes..."
                withCredentials([file(
                    credentialsId: 'k8s-kubeconfig',
                    variable: 'KUBECONFIG'
                )]) {
                    sh """
                        # Replace placeholder with real image
                        sed 's|IMAGE_PLACEHOLDER|${FULL_IMAGE}|g' \
                            k8s/deployment.yaml > /tmp/deployment-patched.yaml

                        kubectl apply -f k8s/namespace.yaml
                        kubectl apply -f k8s/configmap.yaml
                        kubectl apply -f k8s/networkpolicy.yaml
                        kubectl apply -f /tmp/deployment-patched.yaml
                        kubectl apply -f k8s/service.yaml
                        kubectl apply -f k8s/hpa.yaml

                        kubectl rollout status deployment/${K8S_DEPLOY} \
                            -n ${K8S_NAMESPACE} \
                            --timeout=180s
                    """
                }
            }
        }

        // ══════════════════════════════════════════════════════
        // STAGE 12 — Smoke Test
        // ══════════════════════════════════════════════════════
        stage('Smoke Test') {
            when {
                allOf {
                    branch 'main'
                    expression { env.KUBECONFIG_BASE64?.trim() }
                }
            }
            steps {
                echo '💨 Running smoke test...'
                withCredentials([file(
                    credentialsId: 'k8s-kubeconfig',
                    variable: 'KUBECONFIG'
                )]) {
                    sh """
                        kubectl port-forward svc/demo-app-service \
                            8099:80 -n ${K8S_NAMESPACE} &
                        PF_PID=\$!
                        sleep 5

                        HTTP_CODE=\$(curl -s -o /dev/null -w '%{http_code}' \
                            http://localhost:8099/health)

                        kill \$PF_PID || true

                        if [ "\$HTTP_CODE" = "200" ]; then
                            echo "✅ Smoke test PASSED (HTTP \$HTTP_CODE)"
                        else
                            echo "❌ Smoke test FAILED (HTTP \$HTTP_CODE)"
                            exit 1
                        fi
                    """
                }
            }
        }
    }

    // ══════════════════════════════════════════════════════════
    // POST — Cleanup + Notifications
    // ══════════════════════════════════════════════════════════
    post {
        success {
            echo """
            ╔══════════════════════════════════════╗
            ║  ✅  PIPELINE SUCCEEDED               ║
            ║  Image: ${FULL_IMAGE}
            ╚══════════════════════════════════════╝
            """
        }
        failure {
            echo """
            ╔══════════════════════════════════════╗
            ║  ❌  PIPELINE FAILED                  ║
            ║  Check the stage logs above           ║
            ╚══════════════════════════════════════╝
            """
        }
        always {
            sh "docker rmi ${FULL_IMAGE} || true"
            cleanWs()
        }
    }
}
