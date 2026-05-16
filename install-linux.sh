#!/bin/bash
# ============================================================
# 🦞 龙虾+Hermes — Linux 直接安装脚本
# 适用于：Ubuntu 20.04+ / Debian 11+ / CentOS 7+
# ============================================================
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
log() { echo -e "${GREEN}[🦞]${NC} $1"; }
err() { echo -e "${RED}[❌]${NC} $1"; exit 1; }

echo ""
echo "=========================================="
echo "  🦞 龙虾+Hermes — Linux 直接安装"
echo "=========================================="
echo ""

# 检测系统
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
else
    err "无法检测操作系统"
fi
log "检测到系统: $OS"

# 安装 Docker（如果没有）
if ! command -v docker &>/dev/null; then
    log "安装 Docker..."
    curl -fsSL https://get.docker.com | bash
    systemctl enable docker --now 2>/dev/null || service docker start 2>/dev/null
fi

# 克隆部署仓库
INSTALL_DIR="${HOME}/openclaw-hermes"
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"

log "下载安装脚本..."
curl -fsSL -o install-docker.sh "https://raw.githubusercontent.com/fkdls112/hermes-deploy/main/install-docker.sh" 2>/dev/null || {
    log "从本地模板安装..."
    cp /opt/openclaw-deploy/install-docker.sh . 2>/dev/null || true
}

# 执行 Docker 安装
if [ -f install-docker.sh ]; then
    bash install-docker.sh
else
    # 直接创建 compose 文件
    ADMIN_PASSWORD=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 16)
    cat > docker-compose.yml << 'EOF'
version: '3.8'
services:
  openclaw:
    image: ghcr.io/clawdotnet/openclaw.net:latest
    container_name: openclaw-gateway
    ports: ["3000:8080"]
    environment:
      - DEFAULT_MODEL=glm-4-flash
      - GLM_API_KEY=${GLM_KEY:-}
      - GLM_BASE_URL=https://open.bigmodel.cn/api/paas/v4
      - ADMIN_PASSWORD=${ADMIN_PW:-admin123}
    volumes: [openclaw_data:/data]
    restart: unless-stopped
volumes:
  openclaw_data:
EOF
    echo "ADMIN_PW=$ADMIN_PASSWORD" > .env
    docker compose up -d 2>/dev/null || docker-compose up -d
    
    IP=$(hostname -I | awk '{print $1}')
    echo ""
    echo "=========================================="
    echo "  🎉 部署完成！"
    echo "  📱 访问: http://${IP}:3000"
    echo "  🔑 密码: ${ADMIN_PASSWORD}"
    echo "=========================================="
fi

log "安装完成 ✅"
