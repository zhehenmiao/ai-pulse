from fastapi import APIRouter
from sqlalchemy import func, select
from sqlalchemy.orm import selectinload

from ..errors import get_or_404
from ..models import Lesson, LessonProgress, Question, Track
from ..schemas import LessonCompleteResponse, LessonDetailResponse, LessonSummary, TrackItem, TracksResponse
from ..security import CurrentUser, Db, WritableUser, WriteDb
from ..services.progress import LearningDay, ensure_lesson_progress, lesson_status, record_activity

router = APIRouter(tags=["Curriculum"])


def lesson_info(lesson: Lesson, question_count: int, progress: LessonProgress | None) -> dict:
    return {
        "id": lesson.id,
        "track_id": lesson.track_id,
        "title": lesson.title,
        "subtitle": lesson.subtitle,
        "estimated_minutes": lesson.estimated_minutes,
        "xp_reward": lesson.xp_reward,
        "question_count": question_count,
        "status": lesson_status(progress),
    }


@router.get("/tracks")
def get_tracks(db: Db, user: CurrentUser) -> TracksResponse:
    tracks = db.scalars(select(Track).options(selectinload(Track.lessons)).order_by(Track.order, Track.id))
    progress = {
        row.lesson_id: row
        for row in db.scalars(select(LessonProgress).where(LessonProgress.user_id == user.id))
    }
    question_counts = dict(db.execute(
        select(Question.lesson_id, func.count()).group_by(Question.lesson_id)
    ).tuples().all())
    result = []
    for track in tracks:
        lessons = []
        for lesson in track.lessons:
            row = progress.get(lesson.id)
            lessons.append(LessonSummary(
                **lesson_info(lesson, question_counts.get(lesson.id, 0), row),
                order=lesson.order,
                best_score=row.best_score if row is not None else None,
            ))
        result.append(TrackItem(
            id=track.id,
            order=track.order,
            title=track.title,
            subtitle=track.subtitle,
            level=track.level,
            role_focus=track.role_focus,
            accent_color=track.accent_color,
            icon=track.icon,
            completed_count=sum(lesson.status == "completed" for lesson in lessons),
            total_count=len(lessons),
            lessons=lessons,
        ))
    return TracksResponse(tracks=result)


@router.get("/lessons/{lesson_id}")
def get_lesson(lesson_id: str, db: Db, user: CurrentUser) -> LessonDetailResponse:
    lesson = get_or_404(db, Lesson, lesson_id, "Lesson")
    progress = db.get(LessonProgress, (user.id, lesson_id))
    question_count = db.scalar(select(func.count()).where(Question.lesson_id == lesson_id))
    return LessonDetailResponse(
        **lesson_info(lesson, question_count, progress),
        track_title=lesson.track.title,
        cards=lesson.cards,
        tutor_quick_prompts=lesson.tutor_quick_prompts,
    )


@router.post("/lessons/{lesson_id}/complete")
def complete_lesson(lesson_id: str, db: WriteDb, user: WritableUser, today: LearningDay) -> LessonCompleteResponse:
    get_or_404(db, Lesson, lesson_id, "Lesson")
    progress = ensure_lesson_progress(db, user.id, lesson_id)
    xp_awarded = 0
    if not progress.reading_done:
        progress.reading_done = True
        xp_awarded = 20
        user.xp += xp_awarded
        record_activity(user, today)
    return LessonCompleteResponse(
        lesson_id=lesson_id,
        status="completed" if progress.completed else "reading_done",
        xp_awarded=xp_awarded,
        total_xp=user.xp,
        streak_days=user.streak_days,
    )
