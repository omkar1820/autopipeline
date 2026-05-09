#!/bin/bash
##############################################################
#  sonar-setup.sh
#  Runs inside the sonar-setup container.
#  Waits for SonarQube to be ready, then:
#    1. Changes default admin password
#    2. Creates the project
#    3. Generates a token
#    4. Writes token to a shared volume (/sonar-data/token)
#  Jenkins JCasC reads the token from that shared volume.
##############################################################
set -e

SONAR_URL="http://sonarqube:9000"
ADMIN_USER="admin"
ADMIN_PASS_OLD="admin"
ADMIN_PASS_NEW="${SONAR_ADMIN_PASSWORD:-admin123}"
PROJECT_KEY="devsecops-demo-app"
PROJECT_NAME="DevSecOps Demo App"
TOKEN_NAME="jenkins-token"
TOKEN_FILE="/sonar-data/sonar_token"

echo "⏳ Waiting for SonarQube to be ready..."
until curl -sf "${SONAR_URL}/api/system/status" | grep -q '"status":"UP"'; do
  sleep 5
  echo "   still waiting..."
done
echo "✅ SonarQube is up!"

# Change default admin password (SonarQube forces this)
echo "🔑 Setting admin password..."
curl -sf -u "${ADMIN_USER}:${ADMIN_PASS_OLD}" \
  -X POST "${SONAR_URL}/api/users/change_password" \
  -d "login=${ADMIN_USER}&previousPassword=${ADMIN_PASS_OLD}&password=${ADMIN_PASS_NEW}" \
  || echo "   (password may already be changed)"

# Create project
echo "📁 Creating SonarQube project: ${PROJECT_KEY}..."
curl -sf -u "${ADMIN_USER}:${ADMIN_PASS_NEW}" \
  -X POST "${SONAR_URL}/api/projects/create" \
  -d "project=${PROJECT_KEY}&name=${PROJECT_NAME}" \
  || echo "   (project may already exist)"

# Generate token
echo "🔐 Generating SonarQube token..."
RESPONSE=$(curl -sf -u "${ADMIN_USER}:${ADMIN_PASS_NEW}" \
  -X POST "${SONAR_URL}/api/user_tokens/generate" \
  -d "name=${TOKEN_NAME}")

TOKEN=$(echo "$RESPONSE" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  echo "⚠️  Token may already exist. Revoking and regenerating..."
  curl -sf -u "${ADMIN_USER}:${ADMIN_PASS_NEW}" \
    -X POST "${SONAR_URL}/api/user_tokens/revoke" \
    -d "name=${TOKEN_NAME}" || true
  RESPONSE=$(curl -sf -u "${ADMIN_USER}:${ADMIN_PASS_NEW}" \
    -X POST "${SONAR_URL}/api/user_tokens/generate" \
    -d "name=${TOKEN_NAME}")
  TOKEN=$(echo "$RESPONSE" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)
fi

echo "$TOKEN" > "$TOKEN_FILE"
echo "✅ SonarQube token saved to ${TOKEN_FILE}"
echo ""
echo "═══════════════════════════════════════════"
echo "  SonarQube ready at: ${SONAR_URL}"
echo "  Login:  admin / ${ADMIN_PASS_NEW}"
echo "  Token:  ${TOKEN}"
echo "═══════════════════════════════════════════"
