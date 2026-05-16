#!/bin/bash
# ============================================================
# 🦞 龙虾+Hermes 智能助手 — Docker 一键部署脚本
# 适用于：已安装Docker的Linux服务器 / NAS / VPS
# ============================================================
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
log() { echo -e "${GREEN}[🦞]${NC} $1"; }
warn() { echo -e "${YELLOW}[⚠️]${NC} $1"; }
err() { echo -e "${RED}[❌]${NC} $1"; exit 1; }

echo ""
echo "=========================================="
echo "  🦞 龙虾+Hermes 智能助手 — 一键部署"
echo "  OpenClaw Gateway + Hermes Agent"
echo "  免费AI大模型 · 开箱即用"
echo "=========================================="
echo ""

# ---------- 1. 检查 Docker ----------
log "检查 Docker 环境..."
if ! command -v docker &>/dev/null; then
    warn "未检测到 Docker，正在自动安装..."
    curl -fsSL https://get.docker.com | bash
    systemctl enable docker --now 2>/dev/null || true
fi
docker --version || err "Docker 安装失败"

if ! command -v docker-compose &>/dev/null && ! docker compose version &>/dev/null 2>&1; then
    warn "安装 docker-compose..."
    curl -SL "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
fi
log "Docker 环境就绪 ✅"

# ---------- 2. 创建目录 ----------
INSTALL_DIR="${HOME}/openclaw-hermes"
mkdir -p "$INSTALL_DIR" && cd "$INSTALL_DIR"

# ---------- 3. 生成配置 ----------
ADMIN_PASSWORD=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 16)
API_PORT=3000
ADMIN_PORT=3001

log "生成配置文件..."

cat > docker-compose.yml << 'DOCKERCOMPOSE'
version: '3.8'
services:
  # OpenClaw Gateway - AI聊天网关
  openclaw:
    image: ghcr.io/clawdotnet/openclaw.net:latest
    container_name: openclaw-gateway
    ports:
      - "${API_PORT:-3000}:8080"
    environment:
      - DEFAULT_MODEL=glm-4-flash
      - GLM_API_KEY=${GLM_API_KEY:-}
      - GLM_BASE_URL=https://open.bigmodel.cn/api/paas/v4
      - CF_ACCOUNT_ID=${CF_ACCOUNT_ID:-}
      - CF_API_TOKEN=${CF_API_TOKEN:-}
      - ADMIN_PASSWORD=${ADMIN_PASSWORD}
    volumes:
      - openclaw_data:/data
      - ./config:/config
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/health"]
      interval: 30s
      timeout: 10s
      retries: 3

  # Hermes Agent - 智能助手引擎
  hermes:
    image: ghcr.io/nousresearch/hermes-agent:latest
    container_name: hermes-agent
    ports:
      - "${ADMIN_PORT:-3001}:3001"
    environment:
      - OPENAI_API_BASE=${HERMES_API_BASE:-https://open.bigmodel.cn/api/paas/v4}
      - OPENAI_API_KEY=${GLM_API_KEY:-}
    volumes:
      - hermes_data:/data
      - ./hermes-config:/app/config
    restart: unless-stopped

  # Nginx 反向代理（可选）
  nginx:
    image: nginx:alpine
    container_name: openclaw-nginx
    ports:
      - "80:80"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro
    depends_on:
      - openclaw
    restart: unless-stopped
    profiles:
      - full

volumes:
  openclaw_data:
  hermes_data:
DOCKERCOMPOSE

# Nginx 配置
cat > nginx.conf << 'NGINX'
events { worker_connections 1024; }
http {
    server {
        listen 80;
        location / {
            proxy_pass http://openclaw:8080;
            proxy_http_version 1.1;
            proxy_set_header Upgrade $http_upgrade;
            proxy_set_header Connection "upgrade";
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
        }
        location /admin {
            proxy_pass http://hermes:3001;
            proxy_http_version 1.1;
            proxy_set_header Host $host;
        }
    }
}
NGINX

# .env 文件
cat > .env << ENVFILE
API_PORT=$API_PORT
ADMIN_PORT=$ADMIN_PORT
ADMIN_PASSWORD=$ADMIN_PASSWORD
# 填入免费API密钥（可选，不填也能用）
GLM_API_KEY=
CF_ACCOUNT_ID=
CF_API_TOKEN=
ENVFILE

# ---------- 4. 启动服务 ----------
log "启动服务..."
docker compose up -d 2>/dev/null || docker-compose up -d

# ---------- 5. 等待就绪 ----------
log "等待服务启动 (最多60秒)..."
for i in $(seq 1 30); do
    if curl -s http://localhost:${API_PORT}/health >/dev/null 2>&1; then
        log "服务已就绪 ✅"
        break
    fi
    sleep 2
    echo -n "."
done
echo ""

# ---------- 6. 获取IP ----------
SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
[ -z "$SERVER_IP" ] && SERVER_IP=$(ip route get 1 2>/dev/null | awk '{print $7; exit}')
[ -z "$SERVER_IP" ] && SERVER_IP="YOUR_SERVER_IP"

# ---------- 7. 完成 ----------
echo ""
echo "=========================================="
echo "  🎉 部署成功！"
echo "=========================================="
echo ""
echo "  📱 OpenClaw 聊天:  http://${SERVER_IP}:${API_PORT}"
echo "  🖥️  Hermes 管理:   http://${SERVER_IP}:${ADMIN_PORT}"
echo "  🔑 管理员密码:     ${ADMIN_PASSWORD}"
echo ""
echo "  💡 下一步：配置免费API"
echo "     1. 访问 http://${SERVER_IP}:${API_PORT}/admin"
echo "     2. 填入智谱AI / Cloudflare 免费密钥"
echo "     3. 开始使用！"
echo ""
echo "  📋 获取免费API密钥："
echo "     智谱 GLM-4-Flash: https://open.bigmodel.cn (注册即送，永久免费)"
echo "     Cloudflare AI:    https://dash.cloudflare.com (10000次/天免费)"
echo ""
echo "=========================================="
