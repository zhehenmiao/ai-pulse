from datetime import date, datetime, timedelta
from typing import Annotated

from fastapi import Depends, Request
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..models import LessonProgress, MasteredTerm, User
from ..schemas import LessonStatus


def learning_day(request: Request) -> date:
    return datetime.now(request.app.state.learning_timezone).date()


LearningDay = Annotated[date, Depends(learning_day)]


def record_activity(user: User, today: date) -> None:
    if user.last_activity_date != today:
        if user.last_activity_date == today - timedelta(days=1):
            user.streak_days += 1
        else:
            user.streak_days = 1
        user.last_activity_date = today
        user.daily_goal_done = 0
    user.daily_goal_done += 1


def lesson_status(progress: LessonProgress | None) -> LessonStatus:
    if progress is not None:
        if progress.completed:
            return "completed"
        if progress.reading_done:
            return "reading_done"
    return "available"


def ensure_lesson_progress(db: Session, user_id: str, lesson_id: str) -> LessonProgress:
    progress = db.get(LessonProgress, (user_id, lesson_id))
    if progress is None:
        progress = LessonProgress(user_id=user_id, lesson_id=lesson_id)
        db.add(progress)
    return progress


def count_mastered_terms(db: Session, user_id: str) -> int:
    return db.scalar(select(func.count()).select_from(MasteredTerm).where(MasteredTerm.user_id == user_id))
