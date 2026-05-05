from fastapi import FastAPI
from app.routes import users, kids, stories, sentences, progress, speech_attempts
from fastapi.staticfiles import StaticFiles
from dotenv import load_dotenv
import os

load_dotenv()

app = FastAPI(title="Stammer Therapy App Backend")
app.mount("/static", StaticFiles(directory="static"), name="static")
if os.path.exists("media"):
    app.mount("/media", StaticFiles(directory="media"), name="media")


# Register routers
app.include_router(users.router)
app.include_router(kids.router)
app.include_router(stories.router)
app.include_router(sentences.router)
app.include_router(progress.router)
app.include_router(speech_attempts.router, prefix="/speech", tags=["Speech Attempts"])


@app.get("/")
def root():
    return {"message": "Stammer Therapy App API running"}
