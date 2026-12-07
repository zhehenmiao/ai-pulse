from fastapi import APIRouter
from sqlalchemy import select

from ..models import Lesson, MistakeRecord, Question
from ..schemas import MistakeItem, MistakesResponse, QuizQuestion
from ..security import CurrentUser, Db

router = APIRouter(tags=["Mistakes"])


@router.get("/mistakes")
def get_mistakes(db: Db, user: CurrentUser) -> MistakesResponse:
    rows = db.execute(
        select(MistakeRecord, Question, Lesson.title)
        .join(Question, Question.id == MistakeRecord.question_id)
        .join(Lesson, Lesson.id == Question.lesson_id)
        .where(MistakeRecord.user_id == user.id, MistakeRecord.resolved.is_(False))
        .order_by(MistakeRecord.updated_at.desc(), Question.id)
    )
    return MistakesResponse(mistakes=[
        MistakeItem(
            question=QuizQuestion.model_validate(question),
            lesson_title=lesson_title,
            last_selected_option_id=mistake.last_selected_option_id,
            correct_option_id=question.correct_option_id,
            explanation=question.explanation,
            interview_answer=question.interview_answer,
            follow_up=question.follow_up,
            wrong_count=mistake.wrong_count,
            updated_at=mistake.updated_at,
        )
        for mistake, question, lesson_title in rows
    ])
