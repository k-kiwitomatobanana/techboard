#!/bin/bash
set -e

# ============================================
# TechBoard 자동 설치 및 서비스 등록 스크립트
# 지원 OS: Ubuntu 20+, Rocky 8, macOS
# ============================================

INSTALL_DIR="/opt/techboard"
SERVICE_NAME="techboard"
PORT=8000
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_step() { echo -e "\n${GREEN}[STEP]${NC} $1"; }
print_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }
print_ok() { echo -e "${GREEN}[OK]${NC} $1"; }

# --- OS 감지 ---
detect_os() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        OS="macos"
    elif [ -f /etc/os-release ]; then
        . /etc/os-release
        case "$ID" in
            ubuntu) OS="ubuntu" ;;
            rocky)  OS="rocky" ;;
            *)      OS="$ID" ;;
        esac
    else
        print_error "지원하지 않는 OS입니다."
        exit 1
    fi
    echo -e "감지된 OS: ${GREEN}${OS}${NC}"
}

# --- 시스템 패키지 설치 ---
install_packages() {
    print_step "시스템 패키지 설치"

    case "$OS" in
        ubuntu)
            sudo apt update -qq
            sudo apt install -y -qq python3 python3-venv python3-pip git
            PYTHON_CMD="python3"
            ;;
        rocky)
            sudo dnf install -y -q python39 python39-pip git
            PYTHON_CMD="python3.9"
            ;;
        macos)
            if ! command -v brew &> /dev/null; then
                print_warn "Homebrew가 없습니다. 설치합니다..."
                /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
            fi
            brew install python3 git 2>/dev/null || true

            # Anaconda 감지 시 시스템 Python 사용
            if python3 -c "import sys; sys.exit(0 if 'anaconda' in sys.prefix.lower() or 'conda' in sys.prefix.lower() else 1)" 2>/dev/null; then
                print_warn "Anaconda Python 감지. sqlite3 호환성을 위해 시스템 Python을 사용합니다."
                PYTHON_CMD="/usr/bin/python3"
            else
                PYTHON_CMD="python3"
            fi

            # macOS는 홈 디렉토리에 설치
            INSTALL_DIR="$HOME/techboard"
            ;;
    esac

    $PYTHON_CMD --version
    print_ok "패키지 설치 완료"
}

# --- 프로젝트 설치 ---
install_project() {
    print_step "프로젝트 설치 (${INSTALL_DIR})"

    if [ -d "$INSTALL_DIR" ]; then
        print_warn "기존 설치가 존재합니다: ${INSTALL_DIR}"
        read -p "덮어쓸까요? (y/N): " confirm
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            echo "설치를 중단합니다."
            exit 0
        fi
        # 기존 DB 백업
        if [ -f "$INSTALL_DIR/board.db" ]; then
            cp "$INSTALL_DIR/board.db" "/tmp/techboard_board.db.bak"
            print_ok "기존 DB를 /tmp/techboard_board.db.bak 으로 백업했습니다."
        fi
    fi

    if [[ "$OS" == "macos" ]]; then
        git clone https://github.com/k-kiwitomatobanana/techboard.git "$INSTALL_DIR" 2>/dev/null || (cd "$INSTALL_DIR" && git pull)
    else
        sudo git clone https://github.com/k-kiwitomatobanana/techboard.git "$INSTALL_DIR" 2>/dev/null || (cd "$INSTALL_DIR" && sudo git pull)
        sudo chown -R $USER:$USER "$INSTALL_DIR"
    fi

    print_ok "프로젝트 다운로드 완료"
}

# --- 가상환경 및 의존성 ---
setup_venv() {
    print_step "가상환경 생성 및 의존성 설치"

    cd "$INSTALL_DIR"
    $PYTHON_CMD -m venv venv
    source venv/bin/activate
    pip install --quiet -r requirements.txt

    print_ok "의존성 설치 완료"
}

# --- 동작 테스트 ---
test_server() {
    print_step "서버 동작 테스트"

    $INSTALL_DIR/venv/bin/python3 $INSTALL_DIR/main.py &
    SERVER_PID=$!
    sleep 3

    if curl -s http://localhost:${PORT}/api/posts > /dev/null 2>&1; then
        POST_COUNT=$(curl -s http://localhost:${PORT}/api/posts | python3 -c "import sys,json;print(len(json.load(sys.stdin)))" 2>/dev/null || echo "?")
        print_ok "서버 정상 동작 확인 (게시글 ${POST_COUNT}건)"
    else
        print_error "서버 응답 없음. 로그를 확인하세요."
        kill $SERVER_PID 2>/dev/null
        exit 1
    fi

    kill $SERVER_PID 2>/dev/null
    wait $SERVER_PID 2>/dev/null
}

# --- 방화벽 설정 ---
setup_firewall() {
    print_step "방화벽 설정 (포트 ${PORT})"

    case "$OS" in
        ubuntu)
            if command -v ufw &> /dev/null && sudo ufw status | grep -q "active"; then
                sudo ufw allow ${PORT}/tcp
                print_ok "ufw 포트 ${PORT} 허용"
            else
                print_warn "ufw가 비활성 상태입니다. 방화벽 설정을 건너뜁니다."
            fi
            ;;
        rocky)
            if systemctl is-active firewalld &> /dev/null; then
                sudo firewall-cmd --permanent --add-port=${PORT}/tcp
                sudo firewall-cmd --reload
                print_ok "firewalld 포트 ${PORT} 허용"
            else
                print_warn "firewalld가 비활성 상태입니다. 방화벽 설정을 건너뜁니다."
            fi
            ;;
        macos)
            print_warn "macOS는 방화벽 설정을 건너뜁니다."
            ;;
    esac
}

# --- systemd 서비스 등록 (Linux) ---
setup_service() {
    if [[ "$OS" == "macos" ]]; then
        setup_launchd
        return
    fi

    print_step "systemd 서비스 등록"

    sudo tee /etc/systemd/system/${SERVICE_NAME}.service > /dev/null << EOF
[Unit]
Description=TechBoard FastAPI Application
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=${INSTALL_DIR}
ExecStart=${INSTALL_DIR}/venv/bin/python3 ${INSTALL_DIR}/main.py
Restart=always
RestartSec=5
Environment=PATH=${INSTALL_DIR}/venv/bin:/usr/bin:/bin

[Install]
WantedBy=multi-user.target
EOF

    sudo systemctl daemon-reload
    sudo systemctl enable ${SERVICE_NAME}
    sudo systemctl start ${SERVICE_NAME}

    sleep 2

    if sudo systemctl is-active ${SERVICE_NAME} &> /dev/null; then
        print_ok "서비스 등록 및 시작 완료"
    else
        print_error "서비스 시작 실패. 로그 확인: journalctl -u ${SERVICE_NAME} -f"
        exit 1
    fi
}

# --- launchd 서비스 등록 (macOS) ---
setup_launchd() {
    print_step "macOS launchd 서비스 등록"

    PLIST_PATH="$HOME/Library/LaunchAgents/com.techboard.app.plist"

    cat > "$PLIST_PATH" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.techboard.app</string>
    <key>ProgramArguments</key>
    <array>
        <string>${INSTALL_DIR}/venv/bin/python3</string>
        <string>${INSTALL_DIR}/main.py</string>
    </array>
    <key>WorkingDirectory</key>
    <string>${INSTALL_DIR}</string>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>${INSTALL_DIR}/server.log</string>
    <key>StandardErrorPath</key>
    <string>${INSTALL_DIR}/server_error.log</string>
</dict>
</plist>
EOF

    launchctl unload "$PLIST_PATH" 2>/dev/null || true
    launchctl load "$PLIST_PATH"

    sleep 2

    if curl -s http://localhost:${PORT}/api/posts > /dev/null 2>&1; then
        print_ok "launchd 서비스 등록 및 시작 완료"
    else
        print_error "서비스 시작 실패. 로그 확인: cat ${INSTALL_DIR}/server_error.log"
        exit 1
    fi
}

# --- 결과 출력 ---
print_result() {
    echo ""
    echo "============================================"
    echo -e "${GREEN} TechBoard 설치 완료!${NC}"
    echo "============================================"
    echo ""
    echo "  게시판 접속:  http://localhost:${PORT}"
    echo "  API 문서:     http://localhost:${PORT}/docs"
    echo "  설치 경로:    ${INSTALL_DIR}"
    echo ""

    if [[ "$OS" == "macos" ]]; then
        echo "  서비스 관리:"
        echo "    시작:  launchctl load ~/Library/LaunchAgents/com.techboard.app.plist"
        echo "    중지:  launchctl unload ~/Library/LaunchAgents/com.techboard.app.plist"
        echo "    로그:  tail -f ${INSTALL_DIR}/server.log"
    else
        echo "  서비스 관리:"
        echo "    상태:  sudo systemctl status ${SERVICE_NAME}"
        echo "    시작:  sudo systemctl start ${SERVICE_NAME}"
        echo "    중지:  sudo systemctl stop ${SERVICE_NAME}"
        echo "    재시작: sudo systemctl restart ${SERVICE_NAME}"
        echo "    로그:  journalctl -u ${SERVICE_NAME} -f"
    fi

    echo ""
    echo "============================================"
}

# === 메인 실행 ===
echo "============================================"
echo " TechBoard 자동 설치 스크립트"
echo "============================================"

detect_os
install_packages
install_project
setup_venv
test_server
setup_firewall
setup_service
print_result
