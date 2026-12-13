"""Отладочный сервер фронтенда (заглушка бэкенда).

Только чтобы открыть шаблоны в браузере, пока участник 2 не сделал FastAPI.
Настоящее приложение подхватит те же templates/ и static/.
"""

from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

BASE_DIR = Path(__file__).resolve().parent

app = FastAPI(title="Киоск консультаций — фронтенд (заглушка)")
app.mount("/static", StaticFiles(directory=BASE_DIR / "static"), name="static")

templates = Jinja2Templates(directory=BASE_DIR / "templates")


@app.get("/", response_class=HTMLResponse)
def kiosk_page(request: Request) -> HTMLResponse:
    """Киоск студента."""
    return templates.TemplateResponse(
        request=request,
        name="index.html",
        context={"use_mock": True},
    )


@app.get("/teachers", response_class=HTMLResponse)
def teachers_page(request: Request) -> HTMLResponse:
    """Кабинет преподавателя."""
    return templates.TemplateResponse(
        request=request,
        name="teachers.html",
        context={"use_mock": True},
    )


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("app:app", host="127.0.0.1", port=8000, reload=True)
