import re
import sqlite3
from contextlib import asynccontextmanager
from datetime import datetime
from pathlib import Path
from typing import Optional

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates
from pydantic import BaseModel

BASE_DIR = Path(__file__).resolve().parent
DB_PATH = BASE_DIR / "board.db"

# --- Database ---

def get_db():
    conn = sqlite3.connect(str(DB_PATH))
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL")
    return conn


def init_db():
    conn = get_db()
    conn.execute("""
        CREATE TABLE IF NOT EXISTS posts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            author TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
        )
    """)
    conn.commit()

    # Insert test data if table is empty
    row = conn.execute("SELECT COUNT(*) as cnt FROM posts").fetchone()
    if row["cnt"] == 0:
        _insert_test_data(conn)

    conn.close()


def _insert_test_data(conn):
    now = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    test_posts = [
        {
            "title": "FastAPI로 게시판 만들기",
            "content": (
                "FastAPI는 Python 기반의 고성능 웹 프레임워크입니다.\n\n"
                "비동기 처리를 기본 지원하며, 자동으로 Swagger 문서를 생성해줍니다.\n\n"
                "아래는 FastAPI 공식 로고입니다:\n"
                "https://fastapi.tiangolo.com/img/logo-margin/logo-teal.png\n\n"
                "빠른 개발 속도와 높은 성능이 장점입니다."
            ),
            "author": "김개발",
        },
        {
            "title": "SQLite가 의외로 강력한 이유",
            "content": (
                "SQLite는 서버 없이 파일 하나로 동작하는 데이터베이스입니다.\n\n"
                "가벼워 보이지만, 초당 수만 건의 읽기를 처리할 수 있습니다.\n"
                "WAL 모드를 사용하면 동시 읽기 성능이 크게 향상됩니다.\n\n"
                "https://www.sqlite.org/images/sqlite370_banner.gif\n\n"
                "소규모~중규모 프로젝트에서는 오히려 MySQL보다 유리할 수 있습니다."
            ),
            "author": "박DB",
        },
        {
            "title": "2024 웹 개발 트렌드 총정리",
            "content": (
                "올해 웹 개발에서 주목할 트렌드를 정리했습니다.\n\n"
                "1. AI 통합 개발 환경\n"
                "2. Edge Computing & Serverless\n"
                "3. WebAssembly 확산\n"
                "4. 타입 안정성 강화 (TypeScript, Pydantic)\n\n"
                "https://images.unsplash.com/photo-1461749280684-dccba630e2f6?w=600\n\n"
                "개발자로서 지속적인 학습이 중요합니다."
            ),
            "author": "이풀스택",
        },
    ]
    for post in test_posts:
        conn.execute(
            "INSERT INTO posts (title, content, author, created_at, updated_at) VALUES (?, ?, ?, ?, ?)",
            (post["title"], post["content"], post["author"], now, now),
        )
    conn.commit()


# --- Image URL extraction ---

IMAGE_URL_PATTERN = re.compile(
    r'(https?://[^\s<>"\']+\.(?:png|jpg|jpeg|gif|webp|svg|bmp)(?:\?[^\s<>"\']*)?)',
    re.IGNORECASE,
)


def extract_first_image(content: str) -> Optional[str]:
    match = IMAGE_URL_PATTERN.search(content)
    return match.group(1) if match else None


def content_to_html(content: str) -> str:
    """Convert plain text content to HTML, rendering image URLs as <img> tags."""
    import html as html_module

    escaped = html_module.escape(content)
    # Replace image URLs with img tags
    def replace_image_url(m):
        url = m.group(1)
        return f'<a href="{url}" target="_blank"><img src="{url}" alt="image" class="content-image" loading="lazy"></a>'

    result = IMAGE_URL_PATTERN.sub(replace_image_url, escaped)
    # Convert newlines to <br>
    result = result.replace("\n", "<br>")
    return result


# --- Pydantic Models ---

class PostCreate(BaseModel):
    title: str
    content: str
    author: str


class PostUpdate(BaseModel):
    title: Optional[str] = None
    content: Optional[str] = None
    author: Optional[str] = None


# --- App ---

@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    yield

app = FastAPI(title="Board API", lifespan=lifespan)
app.mount("/static", StaticFiles(directory=str(BASE_DIR / "static")), name="static")
templates = Jinja2Templates(directory=str(BASE_DIR / "templates"))
templates.env.filters["content_to_html"] = content_to_html
templates.env.filters["extract_first_image"] = extract_first_image


# --- HTML Pages ---

@app.get("/", response_class=HTMLResponse)
async def index(request: Request):
    conn = get_db()
    posts = conn.execute("SELECT * FROM posts ORDER BY created_at DESC").fetchall()
    conn.close()
    posts_with_thumb = []
    for p in posts:
        post_dict = dict(p)
        post_dict["thumbnail"] = extract_first_image(p["content"])
        posts_with_thumb.append(post_dict)
    return templates.TemplateResponse("index.html", {"request": request, "posts": posts_with_thumb})


@app.get("/posts/new", response_class=HTMLResponse)
async def new_post_page(request: Request):
    return templates.TemplateResponse("create.html", {"request": request})


@app.get("/posts/{post_id}", response_class=HTMLResponse)
async def detail_page(request: Request, post_id: int):
    conn = get_db()
    post = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    conn.close()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    return templates.TemplateResponse("detail.html", {"request": request, "post": dict(post)})


@app.get("/posts/{post_id}/edit", response_class=HTMLResponse)
async def edit_post_page(request: Request, post_id: int):
    conn = get_db()
    post = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    conn.close()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    return templates.TemplateResponse("edit.html", {"request": request, "post": dict(post)})


# --- REST API ---

@app.get("/api/posts")
async def api_list_posts():
    conn = get_db()
    posts = conn.execute("SELECT * FROM posts ORDER BY created_at DESC").fetchall()
    conn.close()
    return [dict(p) for p in posts]


@app.get("/api/posts/{post_id}")
async def api_get_post(post_id: int):
    conn = get_db()
    post = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    conn.close()
    if not post:
        raise HTTPException(status_code=404, detail="Post not found")
    return dict(post)


@app.post("/api/posts", status_code=201)
async def api_create_post(post: PostCreate):
    now = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    conn = get_db()
    cursor = conn.execute(
        "INSERT INTO posts (title, content, author, created_at, updated_at) VALUES (?, ?, ?, ?, ?)",
        (post.title, post.content, post.author, now, now),
    )
    conn.commit()
    new_post = conn.execute("SELECT * FROM posts WHERE id = ?", (cursor.lastrowid,)).fetchone()
    conn.close()
    return dict(new_post)


@app.put("/api/posts/{post_id}")
async def api_update_post(post_id: int, post: PostUpdate):
    conn = get_db()
    existing = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    if not existing:
        conn.close()
        raise HTTPException(status_code=404, detail="Post not found")

    now = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    title = post.title if post.title is not None else existing["title"]
    content = post.content if post.content is not None else existing["content"]
    author = post.author if post.author is not None else existing["author"]

    conn.execute(
        "UPDATE posts SET title=?, content=?, author=?, updated_at=? WHERE id=?",
        (title, content, author, now, post_id),
    )
    conn.commit()
    updated = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    conn.close()
    return dict(updated)


@app.delete("/api/posts/{post_id}")
async def api_delete_post(post_id: int):
    conn = get_db()
    existing = conn.execute("SELECT * FROM posts WHERE id = ?", (post_id,)).fetchone()
    if not existing:
        conn.close()
        raise HTTPException(status_code=404, detail="Post not found")
    conn.execute("DELETE FROM posts WHERE id = ?", (post_id,))
    conn.commit()
    conn.close()
    return {"message": "Post deleted"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
