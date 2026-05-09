# DevSecOps Pipeline — Fully Automated

> **Runs entirely through the pipeline. Zero manual steps after bootstrap.**

## ⚡ How to Run (2 steps only)

### Step 1 — Fill in `.env`
```bash
cp .env.example .env
nano .env          # set GIT_REPO_URL, DOCKERHUB_USER, DOCKERHUB_PASS
```

### Step 2 — Bootstrap
```bash
chmod +x bootstrap.sh
./bootstrap.sh
```

That's it. Everything else is automated:
- Jenkins image builds with ALL tools pre-installed (Trivy, Terraform, kubectl, SonarScanner, Node.js)
- SonarQube is auto-configured (project created, token generated)
- Jenkins is auto-configured via JCasC (credentials, SonarQube server, pipeline job)
- Pipeline job is auto-created and auto-triggered on first start
- Pipeline polls Git every 5 minutes for new commits

---

## What the pipeline does automatically

```
Stage 0  Load SonarQube token (written by sonar-setup container)
Stage 1  Checkout source code from Git
Stage 2  npm ci — install dependencies
Stage 3  ESLint — code linting
Stage 4  Jest — unit tests + coverage report
Stage 5  SonarQube — static analysis (SAST)
Stage 6  Quality Gate — fail if quality gate not passed
Stage 7  Docker build — multi-stage image
Stage 8  Trivy — CVE + secret scan (fails on CRITICAL)
Stage 9  Push — Docker Hub
Stage 10 Terraform — provision AWS EKS (main branch + AWS creds only)
Stage 11 K8s Deploy — kubectl apply + rollout status
Stage 12 Smoke Test — hit /health post-deploy
```

Stages 10–12 only run when:
- Branch is `main`
- `KUBECONFIG_BASE64` is set in `.env`

---

## Project Structure

```
auto-devops/
├── .env.example          ← Copy to .env and fill in (only file you edit)
├── bootstrap.sh          ← Run this once
├── docker-compose.yml    ← Full stack definition
├── Jenkinsfile           ← All 12 pipeline stages
│
├── jenkins/
│   ├── Dockerfile        ← Pre-installs Trivy, Terraform, kubectl, Node.js, SonarScanner
│   ├── plugins.txt       ← All Jenkins plugins pre-installed
│   ├── casc/
│   │   └── jenkins.yaml  ← Auto-configures Jenkins via JCasC
│   ├── init.groovy.d/
│   │   └── auto-trigger.groovy ← Triggers first build automatically
│   └── sonar-setup.sh    ← Auto-configures SonarQube + writes token
│
├── app/
│   ├── server.js         ← Express app (3 endpoints)
│   ├── server.test.js    ← Jest tests
│   ├── Dockerfile        ← Multi-stage, non-root
│   └── package.json
│
├── k8s/
│   ├── namespace.yaml
│   ├── deployment.yaml   ← IMAGE_PLACEHOLDER replaced by pipeline
│   └── service.yaml      ← LoadBalancer + HPA + NetworkPolicy
│
└── terraform/
    └── main.tf           ← AWS VPC + EKS cluster
```

---

## Optional: Kubernetes (local with Minikube)

```bash
# Install minikube
minikube start

# Get kubeconfig as base64 and add to .env
base64 -w 0 ~/.kube/config
# Paste output as KUBECONFIG_BASE64 in .env

# Restart
docker compose restart jenkins
```

---

## Teardown

```bash
docker compose down -v    # stop and remove all containers + volumes
```
