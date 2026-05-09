FROM jenkins/jenkins:lts-jdk17

USER root

# ── System packages ──────────────────────────────────────────
RUN apt-get update -qq && apt-get install -y --no-install-recommends \
    curl wget unzip gnupg lsb-release \
    apt-transport-https ca-certificates \
    software-properties-common git && \
    rm -rf /var/lib/apt/lists/*

# ── Docker CLI (so Jenkins can build images) ─────────────────
RUN curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor \
      -o /usr/share/keyrings/docker.gpg && \
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker.gpg] \
      https://download.docker.com/linux/debian $(lsb_release -cs) stable" \
      > /etc/apt/sources.list.d/docker.list && \
    apt-get update -qq && \
    apt-get install -y --no-install-recommends docker-ce-cli && \
    rm -rf /var/lib/apt/lists/*

# ── Node.js 18 ───────────────────────────────────────────────
RUN curl -fsSL https://deb.nodesource.com/setup_18.x | bash - && \
    apt-get install -y --no-install-recommends nodejs && \
    rm -rf /var/lib/apt/lists/*

# ── Trivy ────────────────────────────────────────────────────
RUN wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key \
      | gpg --dearmor -o /usr/share/keyrings/trivy.gpg && \
    echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] \
      https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" \
      > /etc/apt/sources.list.d/trivy.list && \
    apt-get update -qq && \
    apt-get install -y --no-install-recommends trivy && \
    rm -rf /var/lib/apt/lists/*

# ── Terraform ────────────────────────────────────────────────
RUN TERRAFORM_VERSION=1.7.5 && \
    wget -q https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip && \
    unzip terraform_${TERRAFORM_VERSION}_linux_amd64.zip -d /usr/local/bin/ && \
    rm terraform_${TERRAFORM_VERSION}_linux_amd64.zip

# ── kubectl ──────────────────────────────────────────────────
RUN curl -LO "https://dl.k8s.io/release/$(curl -sL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && \
    install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
    rm kubectl

# ── SonarScanner CLI ─────────────────────────────────────────
RUN SONAR_VERSION=5.0.1.3006 && \
    wget -q https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-${SONAR_VERSION}-linux.zip && \
    unzip -q sonar-scanner-cli-${SONAR_VERSION}-linux.zip -d /opt/ && \
    ln -s /opt/sonar-scanner-${SONAR_VERSION}-linux/bin/sonar-scanner /usr/local/bin/sonar-scanner && \
    rm sonar-scanner-cli-${SONAR_VERSION}-linux.zip

# ── Pre-install Jenkins plugins via plugin manager ───────────
COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

# ── Jenkins config-as-code (JCasC) files ────────────────────
COPY casc/jenkins.yaml /usr/share/jenkins/ref/jenkins.yaml
ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/ref/jenkins.yaml

# ── Seed job groovy script ───────────────────────────────────
COPY init.groovy.d/ /usr/share/jenkins/ref/init.groovy.d/

# ── Skip setup wizard ────────────────────────────────────────
ENV JAVA_OPTS="-Djenkins.install.runSetupWizard=false"

USER jenkins
