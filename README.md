# TechBoard

FastAPI + SQLite 기반의 경량 게시판 애플리케이션.

## 기술 스택

- **Backend**: Python 3.9, FastAPI 0.115.0, Uvicorn
- **Database**: SQLite (WAL 모드)
- **Frontend**: Jinja2 SSR, Vanilla CSS/JS

## 실행 방법

```bash
# 가상환경 생성 및 활성화
python3 -m venv venv
source venv/bin/activate

# 의존성 설치
pip install -r requirements.txt

# 서버 실행
python3 main.py
```

http://localhost:8000 에서 접속 가능.

## API 엔드포인트

| Method | URL | 설명 |
|--------|-----|------|
| `GET` | `/api/posts` | 전체 목록 조회 |
| `GET` | `/api/posts/{id}` | 단건 조회 |
| `POST` | `/api/posts` | 생성 |
| `PUT` | `/api/posts/{id}` | 수정 |
| `DELETE` | `/api/posts/{id}` | 삭제 |

Swagger 문서: http://localhost:8000/docs

## 요청/응답 예시

```bash
# 글 생성
curl -X POST http://localhost:8000/api/posts \
  -H "Content-Type: application/json" \
  -d '{"title": "제목", "content": "본문 내용", "author": "작성자"}'

# 글 수정
curl -X PUT http://localhost:8000/api/posts/1 \
  -H "Content-Type: application/json" \
  -d '{"title": "수정된 제목"}'

# 글 삭제
curl -X DELETE http://localhost:8000/api/posts/1
```

## 주요 기능

- 게시글 CRUD (생성/조회/수정/삭제)
- 카드형 게시글 리스트 (GPTers 스타일)
- 본문 내 이미지 URL 자동 감지 및 렌더링
- 반응형 디자인 (모바일 대응)
- 서버 시작 시 테스트 데이터 자동 삽입

## 프로젝트 구조

```
├── main.py              # FastAPI 앱 (라우트, 모델, DB)
├── requirements.txt     # 의존성
├── static/
│   └── style.css        # 스타일시트
└── templates/
    ├── base.html        # 공통 레이아웃
    ├── index.html       # 게시글 리스트
    ├── detail.html      # 게시글 상세
    ├── create.html      # 글쓰기
    └── edit.html        # 글수정
```
