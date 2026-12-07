from fastapi import HTTPException
from sqlalchemy.orm import Session

from ..models import MistakeRecord, Question, QuestionStats, utc_now
from ..schemas import QuizAnswerItem, QuizQuestionResult


def selected_option(question: Question, option_id: str) -> dict:
    for option in question.options:
        if option["id"] == option_id:
            return option
    raise HTTPException(422, f"Unknown option for question {question.id}")


def grade(question: Question, answer: QuizAnswerItem) -> QuizQuestionResult:
    selected_option(question, answer.selected_option_id)
    correct = question.correct_option_id == answer.selected_option_id
    return QuizQuestionResult(
        question_id=question.id,
        selected_option_id=answer.selected_option_id,
        correct_option_id=question.correct_option_id,
        is_correct=correct,
        explanation=question.explanation,
        wrong_hint=None if correct else question.wrong_option_hints.get(answer.selected_option_id),
        interview_answer=question.interview_answer,
        follow_up=question.follow_up,
    )


def record_results(db: Session, user_id: str, results: list[QuizQuestionResult]) -> None:
    now = utc_now()
    for result in results:
        question_id = result.question_id
        stats = db.get(QuestionStats, (user_id, question_id))
        if stats is None:
            stats = QuestionStats(user_id=user_id, question_id=question_id, answered=0, correct=0)
            db.add(stats)
        stats.answered += 1
        stats.correct += int(result.is_correct)

        mistake = db.get(MistakeRecord, (user_id, question_id))
        if result.is_correct:
            if mistake is not None:
                mistake.resolved = True
                mistake.updated_at = now
            continue
        if mistake is None:
            mistake = MistakeRecord(user_id=user_id, question_id=question_id, wrong_count=0)
            db.add(mistake)
        mistake.last_selected_option_id = result.selected_option_id
        mistake.wrong_count += 1
        mistake.resolved = False
        mistake.updated_at = now
