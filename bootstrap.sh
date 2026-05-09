#!/bin/bash
###############################################################
#  bootstrap.sh — THE ONLY SCRIPT YOU NEED TO RUN
#  Usage:  ./bootstrap.sh
###############################################################
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

echo -e "${CYAN}"
echo "  ██████╗ ███████╗██╗   ██╗███████╗███████╗ ██████╗  ██████╗ ███████╗"
echo "  ██╔══██╗██╔════╝██║   ██║██╔════╝██╔════╝██╔════╝ ██╔═══██╗██╔════╝"
echo "  ██║  ██║█████╗  ██║   ██║███████╗█████╗  ██║      ██║   ██║███████╗"
echo "  ██║  ██║██╔══╝  ╚██╗ ██╔╝╚════██║██╔══╝  ██║      ██║   ██║╚════██║"
echo "  ██████╔╝███████╗ ╚████╔╝ ███████║███████╗╚██████╗ ╚██████╔╝███████║"
echo "  ╚═════╝ ╚══════╝  ╚═══╝  ╚══════╝╚══════╝ ╚═════╝  ╚═════╝ ╚══════╝"
echo -e "${NC}"
echo -e "${BLUE}  Fully Automated DevSecOps Pipeline Bootstrap${NC}"
echo "  Jenkins + SonarQube + Trivy + Kubernetes + Terraform"
echo ""

# ── Check prerequisites ─────────────────────────────────────
echo -e "${YELLOW}[1/5] Checking prerequisites...${NC}"
for cmd in docker git; do
  if ! command -v $cmd &>/dev/null; then
    echo -e "${RED}✗ $cmd not found. Please install it first.${NC}"; exit 1
  else
    echo -e "${GREEN}✓ $cmd found${NC}"
  fi
done

if ! docker compose version &>/dev/null; then
  echo -e "${RED}✗ docker compose not found.${NC}"; exit 1
fi
echo -e "${GREEN}✓ docker compose found${NC}"

# ── Create .env from example if it doesn't exist ────────────
echo ""
echo -e "${YELLOW}[2/5] Checking .env file...${NC}"
if [ ! -f ".env" ]; then
  cp .env.example .env
  echo -e "${YELLOW}⚠  .env created from .env.example${NC}"
  echo ""
  echo -e "${RED}╔════════════════════════════════════════════════════╗${NC}"
  echo -e "${RED}║  REQUIRED: Edit .env before continuing!            ║${NC}"
  echo -e "${RED}║                                                    ║${NC}"
  echo -e "${RED}║  Set these values in .env:                         ║${NC}"
  echo -e "${RED}║    GIT_REPO_URL  = your GitHub repo URL            ║${NC}"
  echo -e "${RED}║    DOCKERHUB_USER = your Docker Hub username       ║${NC}"
  echo -e "${RED}║    DOCKERHUB_PASS = your Docker Hub password/token ║${NC}"
  echo -e "${RED}╚════════════════════════════════════════════════════╝${NC}"
  echo ""
  read -p "  Press ENTER after editing .env to continue, or CTRL+C to stop: "
fi

# Validate required fields
source .env
if [ "$GIT_REPO_URL" = "https://github.com/YOUR_USERNAME/YOUR_REPO.git" ] || [ -z "$GIT_REPO_URL" ]; then
  echo -e "${RED}✗ GIT_REPO_URL is not set in .env${NC}"; exit 1
fi
if [ -z "$DOCKERHUB_USER" ] || [ "$DOCKERHUB_USER" = "your_dockerhub_username" ]; then
  echo -e "${RED}✗ DOCKERHUB_USER is not set in .env${NC}"; exit 1
fi
echo -e "${GREEN}✓ .env looks good${NC}"

# ── System settings for SonarQube ───────────────────────────
echo ""
echo -e "${YELLOW}[3/5] Applying system settings for SonarQube...${NC}"
sudo sysctl -w vm.max_map_count=524288 2>/dev/null && \
  echo -e "${GREEN}✓ vm.max_map_count set${NC}" || \
  echo -e "${YELLOW}⚠  Could not set vm.max_map_count (may need root)${NC}"

# ── Build and start ──────────────────────────────────────────
echo ""
echo -e "${YELLOW}[4/5] Building Jenkins image and starting stack...${NC}"
echo "  (This takes 3-5 minutes on first run while downloading tools)"
echo ""
docker compose build --no-cache jenkins
docker compose up -d

# ── Wait and report ──────────────────────────────────────────
echo ""
echo -e "${YELLOW}[5/5] Waiting for services to be ready...${NC}"

# Wait for Jenkins
echo -n "  Jenkins: "
until curl -sf http://localhost:8080/login &>/dev/null; do
  echo -n "."; sleep 5
done
echo -e " ${GREEN}ready!${NC}"

# Wait for SonarQube
echo -n "  SonarQube: "
until curl -sf http://localhost:9000/api/system/status 2>/dev/null | grep -q '"status":"UP"'; do
  echo -n "."; sleep 5
done
echo -e " ${GREEN}ready!${NC}"

echo ""
echo -e "${GREEN}╔════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  ✅  STACK IS UP AND RUNNING!                          ║${NC}"
echo -e "${GREEN}╠════════════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║                                                        ║${NC}"
echo -e "${GREEN}║  Jenkins:    http://localhost:8080                     ║${NC}"
echo -e "${GREEN}║  Login:      admin / ${JENKINS_ADMIN_PASSWORD:-admin123}                        ║${NC}"
echo -e "${GREEN}║                                                        ║${NC}"
echo -e "${GREEN}║  SonarQube:  http://localhost:9000                     ║${NC}"
echo -e "${GREEN}║  Login:      admin / ${SONAR_ADMIN_PASSWORD:-admin123}                        ║${NC}"
echo -e "${GREEN}║                                                        ║${NC}"
echo -e "${GREEN}║  Pipeline:   auto-created as 'devsecops-pipeline'      ║${NC}"
echo -e "${GREEN}║              First build triggers automatically!       ║${NC}"
echo -e "${GREEN}║                                                        ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "  ${CYAN}Pipeline runs automatically every 5 minutes on new commits.${NC}"
echo -e "  ${CYAN}Trigger manually: Jenkins → devsecops-pipeline → Build Now${NC}"
echo ""
