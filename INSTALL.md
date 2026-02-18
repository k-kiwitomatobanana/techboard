# TechBoard 설치 매뉴얼

다른 서버에 TechBoard를 설치하고 실행하는 방법을 OS별로 안내합니다.

---

## 목차

0. [빠른 설치 (자동 스크립트)](#0-빠른-설치-자동-스크립트)
1. [Ubuntu 20.04 / 22.04 / 24.04](#1-ubuntu-2004--2204--2404)
2. [Rocky Linux 8](#2-rocky-linux-8)
3. [macOS](#3-macos)
4. [공통: 서비스 등록 (systemd)](#4-공통-서비스-등록-systemd)
5. [공통: 방화벽 설정](#5-공통-방화벽-설정)
6. [문제 해결](#6-문제-해결)

---

## 0. 빠른 설치 (자동 스크립트)

OS를 자동 감지하여 패키지 설치 → 프로젝트 다운로드 → 가상환경 구성 → 동작 테스트 → 방화벽 설정 → 서비스 등록까지 한 번에 수행합니다.

```bash
git clone https://github.com/k-kiwitomatobanana/techboard.git
cd techboard
bash install.sh
```

### 스크립트가 수행하는 작업

| 순서 | 작업 | 설명 |
|------|------|------|
| 1 | OS 감지 | Ubuntu / Rocky / macOS 자동 판별 |
| 2 | 패키지 설치 | Python, git 등 필수 패키지 |
| 3 | 프로젝트 설치 | `/opt/techboard` (Linux) 또는 `~/techboard` (macOS)에 설치 |
| 4 | 가상환경 구성 | venv 생성 + pip install |
| 5 | 동작 테스트 | 서버 기동 후 API 응답 확인 |
| 6 | 방화벽 설정 | 8000번 포트 허용 (ufw / firewalld) |
| 7 | 서비스 등록 | systemd (Linux) / launchd (macOS) 자동 등록 |

### 설치 완료 후

```
============================================
 TechBoard 설치 완료!
============================================

  게시판 접속:  http://localhost:8000
  API 문서:     http://localhost:8000/docs
  설치 경로:    /opt/techboard

  서비스 관리:
    상태:  sudo systemctl status techboard
    시작:  sudo systemctl start techboard
    중지:  sudo systemctl stop techboard
    재시작: sudo systemctl restart techboard
    로그:  journalctl -u techboard -f

============================================
```

> 수동으로 설치하려면 아래 OS별 가이드를 따르세요.

---

## 1. Ubuntu 20.04 / 22.04 / 24.04

### 1-1. 시스템 패키지 설치

```bash
sudo apt update
sudo apt install -y python3 python3-venv python3-pip git
```

### 1-2. Python 버전 확인

```bash
python3 --version
```

Python 3.8 이상이면 됩니다. Ubuntu 20.04는 3.8, 22.04는 3.10, 24.04는 3.12가 기본 설치됩니다.

### 1-3. 프로젝트 다운로드

```bash
cd /opt
sudo git clone https://github.com/k-kiwitomatobanana/techboard.git
sudo chown -R $USER:$USER /opt/techboard
cd /opt/techboard
```

> 설치 경로는 `/opt/techboard`를 기준으로 합니다. 원하는 경로로 변경 가능합니다.

### 1-4. 가상환경 생성 및 의존성 설치

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### 1-5. 서버 실행 (테스트)

```bash
python3 main.py
```

브라우저에서 `http://서버IP:8000` 으로 접속하여 확인합니다.

`Ctrl+C`로 종료합니다.

### 1-6. 백그라운드 실행

```bash
nohup /opt/techboard/venv/bin/python3 /opt/techboard/main.py > /opt/techboard/server.log 2>&1 &
```

로그 확인:

```bash
tail -f /opt/techboard/server.log
```

종료:

```bash
pkill -f "python3 /opt/techboard/main.py"
```

---

## 2. Rocky Linux 8

### 2-1. 시스템 패키지 설치

```bash
sudo dnf install -y python39 python39-pip git
```

> Rocky 8은 기본 Python이 3.6이므로, 반드시 `python39` 패키지를 설치해야 합니다.

### 2-2. Python 버전 확인

```bash
python3.9 --version
```

`Python 3.9.x`가 출력되면 정상입니다.

### 2-3. 프로젝트 다운로드

```bash
cd /opt
sudo git clone https://github.com/k-kiwitomatobanana/techboard.git
sudo chown -R $USER:$USER /opt/techboard
cd /opt/techboard
```

### 2-4. 가상환경 생성 및 의존성 설치

```bash
python3.9 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### 2-5. 서버 실행 (테스트)

```bash
python3 main.py
```

브라우저에서 `http://서버IP:8000` 으로 접속하여 확인합니다.

`Ctrl+C`로 종료합니다.

### 2-6. 백그라운드 실행

```bash
nohup /opt/techboard/venv/bin/python3 /opt/techboard/main.py > /opt/techboard/server.log 2>&1 &
```

로그 확인:

```bash
tail -f /opt/techboard/server.log
```

종료:

```bash
pkill -f "python3 /opt/techboard/main.py"
```

---

## 3. macOS

### 3-1. Homebrew 설치 (없는 경우)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### 3-2. Python 설치

```bash
brew install python3 git
```

또는 macOS 내장 Python(`/usr/bin/python3`)을 사용해도 됩니다.

### 3-3. Python 버전 확인

```bash
python3 --version
```

Python 3.8 이상이면 됩니다.

### 3-4. 프로젝트 다운로드

```bash
cd ~/
git clone https://github.com/k-kiwitomatobanana/techboard.git
cd techboard
```

### 3-5. 가상환경 생성 및 의존성 설치

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

> Anaconda Python 사용 시 sqlite3 호환 문제가 발생할 수 있습니다.
> 이 경우 `/usr/bin/python3 -m venv venv` 로 시스템 Python을 사용하세요.

### 3-6. 서버 실행

```bash
python3 main.py
```

브라우저에서 http://localhost:8000 으로 접속하여 확인합니다.

### 3-7. 백그라운드 실행

```bash
nohup ~/techboard/venv/bin/python3 ~/techboard/main.py > ~/techboard/server.log 2>&1 &
```

---

## 4. 공통: 서비스 등록 (systemd)

Ubuntu, Rocky Linux에서 서버 재부팅 시 자동 실행되도록 systemd 서비스로 등록합니다.

### 4-1. 서비스 파일 생성

```bash
sudo tee /etc/systemd/system/techboard.service << 'EOF'
[Unit]
Description=TechBoard FastAPI Application
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/techboard
ExecStart=/opt/techboard/venv/bin/python3 /opt/techboard/main.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
```

> `User=root` 부분을 실제 실행할 사용자로 변경하세요.

### 4-2. 서비스 시작

```bash
sudo systemctl daemon-reload
sudo systemctl enable techboard    # 부팅 시 자동 시작
sudo systemctl start techboard     # 지금 시작
```

### 4-3. 서비스 관리 명령어

```bash
sudo systemctl status techboard    # 상태 확인
sudo systemctl stop techboard      # 중지
sudo systemctl restart techboard   # 재시작
journalctl -u techboard -f         # 로그 실시간 확인
```

---

## 5. 공통: 방화벽 설정

### Ubuntu (ufw)

```bash
sudo ufw allow 8000/tcp
sudo ufw reload
```

### Rocky Linux (firewalld)

```bash
sudo firewall-cmd --permanent --add-port=8000/tcp
sudo firewall-cmd --reload
```

### 확인

외부에서 `http://서버IP:8000` 으로 접속되는지 확인합니다.

---

## 6. 문제 해결

### sqlite3 import 에러 (Anaconda 환경)

```
ImportError: dlopen(..._sqlite3.cpython-311-darwin.so...): Symbol not found: _sqlite3_enable_load_extension
```

**원인**: Anaconda Python과 시스템 sqlite3 라이브러리 간 호환성 문제.

**해결**: 시스템 Python으로 가상환경을 생성합니다.

```bash
# macOS
/usr/bin/python3 -m venv venv

# Linux
/usr/bin/python3.9 -m venv venv
```

### 포트 충돌

```
ERROR: [Errno 98] Address already in use
```

**원인**: 8000번 포트를 다른 프로세스가 사용 중.

**해결**:

```bash
# 포트 사용 프로세스 확인
lsof -i :8000

# 해당 프로세스 종료
kill -9 <PID>
```

또는 `main.py`에서 포트를 변경합니다:

```python
uvicorn.run("main:app", host="0.0.0.0", port=9000, reload=True)
```

### DB 초기화 (데이터 리셋)

```bash
rm /opt/techboard/board.db*
sudo systemctl restart techboard
```

서버 재시작 시 테스트 데이터 3건이 자동 삽입됩니다.
