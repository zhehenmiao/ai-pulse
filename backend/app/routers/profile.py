from fastapi import APIRouter
from sqlalchemy import func, select
from sqlalchemy.orm import selectinload

from ..models import GlossaryTerm, Lesson, LessonProgress, MistakeRecord, Question, QuestionStats, Track
from ..schemas import TrackMastery, UserProfile, UserSummaryResponse
from ..security import CurrentUser, Db
from ..services.progress import LearningDay, count_mastered_terms

router = APIRouter(tags=["Profile"])


@router.get("/me/summary")
def summary(db: Db, user: CurrentUser, today: LearningDay) -> UserSummaryResponse:
    tracks = db.scalars(select(Track).options(selectinload(Track.lessons)).order_by(Track.order, Track.id))
    completed_lessons = set(db.scalars(
        select(LessonProgress.lesson_id).where(
            LessonProgress.user_id == user.id, LessonProgress.completed.is_(True)
        )
    ))
    question_totals = {
        track_id: (answered, correct)
        for track_id, answered, correct in db.execute(
            select(Lesson.track_id, func.sum(QuestionStats.answered), func.sum(QuestionStats.correct))
            .join(Question, Question.lesson_id == Lesson.id)
            .join(QuestionStats, QuestionStats.question_id == Question.id)
            .where(QuestionStats.user_id == user.id)
            .group_by(Lesson.track_id)
        )
    }
    mastery = []
    next_lesson = None
    for track in tracks:
        answered, correct = question_totals.get(track.id, (0, 0))
        mastery.append(TrackMastery(
            track_id=track.id,
            title=track.title,
            completed_lessons=sum(lesson.id in completed_lessons for lesson in track.lessons),
            total_lessons=len(track.lessons),
            accuracy_rate=correct / answered if answered else 0.0,
        ))
        if next_lesson is None:
            next_lesson = next((lesson.id for lesson in track.lessons if lesson.id not in completed_lessons), None)

    total_answered = sum(answered for answered, _ in question_totals.values())
    total_correct = sum(correct for _, correct in question_totals.values())
    unresolved = db.scalar(select(func.count()).select_from(MistakeRecord).where(
        MistakeRecord.user_id == user.id, MistakeRecord.resolved.is_(False)
    ))
    return UserSummaryResponse(
        user=UserProfile.model_validate(user),
        daily_goal_done=user.daily_goal_done if user.last_activity_date == today else 0,
        daily_goal_target=user.daily_goal_target,
        completed_lessons_count=len(completed_lessons),
        total_lessons_count=sum(track.total_lessons for track in mastery),
        total_questions_answered=total_answered,
        overall_accuracy=total_correct / total_answered if total_answered else 0.0,
        unresolved_mistakes_count=unresolved,
        mastered_terms_count=count_mastered_terms(db, user.id),
        total_terms_count=db.scalar(select(func.count()).select_from(GlossaryTerm)),
        next_recommended_lesson_id=next_lesson,
        track_mastery=mastery,
    )
