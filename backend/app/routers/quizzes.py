from typing import Annotated

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import and_, func, select

from ..errors import get_or_404
from ..models import Lesson, MistakeRecord, Question, Track
from ..schemas import (
    Frequency,
    QuizCheckRequest,
    QuizListResponse,
    QuizQuestion,
    QuizQuestionResult,
    QuizSubmitRequest,
    QuizSubmitResponse,
)
from ..security import CurrentUser, Db, WritableUser, WriteDb
from ..services.progress import LearningDay, ensure_lesson_progress, record_activity
from ..services.quizzes import grade, record_results

router = APIRouter(tags=["Quiz"])


@router.get("/lessons/{lesson_id}/quiz")
def lesson_quiz(lesson_id: str, db: Db, _user: CurrentUser) -> QuizListResponse:
    lesson = get_or_404(db, Lesson, lesson_id, "Lesson")
    return QuizListResponse(
        lesson_id=lesson.id,
        lesson_title=lesson.title,
        questions=[QuizQuestion.model_validate(question) for question in lesson.questions],
    )


@router.get("/quizzes/daily-sprint")
def daily_sprint(
    db: Db,
    user: CurrentUser,
    count: Annotated[int, Query(ge=1, le=20)] = 8,
    track_id: str | None = None,
    role_tag: str | None = None,
    freq: Frequency | None = None,
) -> QuizListResponse:
    query = (
        select(Question)
        .join(Lesson)
        .outerjoin(MistakeRecord, and_(
            MistakeRecord.question_id == Question.id,
            MistakeRecord.user_id == user.id,
            MistakeRecord.resolved.is_(False),
        ))
        .order_by(MistakeRecord.question_id.is_(None), func.random())
        .limit(count)
    )
    title = "大厂高频综合快刷"
    if track_id is not None:
        query = query.where(Lesson.track_id == track_id)
        track = db.get(Track, track_id)
        title = f"{track.title if track else '赛道'} · 专项刷题"
    elif role_tag is not None:
        title = f"{role_tag} · 大厂面试专场"
    elif freq == "必考":
        title = "大厂必考题冲刺"

    if role_tag is not None:
        query = query.where(Question.role_tag == role_tag)
    if freq is not None:
        query = query.where(Question.interview_freq == freq)
    return QuizListResponse(
        lesson_id=track_id or role_tag or "daily-sprint",
        lesson_title=title,
        questions=[QuizQuestion.model_validate(question) for question in db.scalars(query)],
    )


@router.post("/quizzes/check")
def check_question(payload: QuizCheckRequest, db: Db, _user: CurrentUser) -> QuizQuestionResult:
    question = get_or_404(db, Question, payload.question_id, "Question")
    return grade(question, payload)


@router.post("/quizzes/submit")
def submit_quiz(payload: QuizSubmitRequest, db: WriteDb, user: WritableUser, today: LearningDay) -> QuizSubmitResponse:
    question_ids = {answer.question_id for answer in payload.answers}
    if len(question_ids) != len(payload.answers):
        raise HTTPException(422, "Each question can be answered once per submission")
    questions = {
        question.id: question
        for question in db.scalars(select(Question).where(Question.id.in_(question_ids)))
    }
    if len(questions) != len(question_ids):
        raise HTTPException(404, "Question not found")

    lesson = None
    if payload.mode == "lesson":
        lesson_ids = {question.lesson_id for question in questions.values()}
        if payload.lesson_id is not None:
            lesson = get_or_404(db, Lesson, payload.lesson_id, "Lesson")
        elif len(lesson_ids) == 1:
            lesson = get_or_404(db, Lesson, next(iter(lesson_ids)), "Lesson")
        if lesson is None or lesson_ids != {lesson.id}:
            raise HTTPException(422, "Lesson submissions must use questions from a single matching lesson")

    results = [grade(questions[answer.question_id], answer) for answer in payload.answers]
    correct_count = sum(result.is_correct for result in results)
    total_count = len(results)
    score_percent = (200 * correct_count + total_count) // (2 * total_count)
    xp_awarded = correct_count * 15
    lesson_completed = lesson is not None and correct_count * 5 >= total_count * 3
    if lesson is not None:
        progress = ensure_lesson_progress(db, user.id, lesson.id)
        progress.best_score = max(progress.best_score or 0, score_percent)
        if lesson_completed and not progress.completed:
            progress.completed = True
            xp_awarded += lesson.xp_reward

    record_results(db, user.id, results)
    user.xp += xp_awarded
    record_activity(user, today)
    return QuizSubmitResponse(
        correct_count=correct_count,
        total_count=total_count,
        score_percent=score_percent,
        xp_awarded=xp_awarded,
        total_xp=user.xp,
        streak_days=user.streak_days,
        lesson_completed=lesson_completed,
        results=results,
    )
