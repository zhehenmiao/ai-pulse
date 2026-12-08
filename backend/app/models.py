from datetime import date, datetime, timezone
from uuid import uuid4

from sqlalchemy import JSON, DateTime, ForeignKey, String
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


def utc_now() -> datetime:
    # SQLite stores UTC datetimes without a timezone. Schemas attach UTC for the API.
    return datetime.now(timezone.utc).replace(tzinfo=None)


class Base(DeclarativeBase):
    pass


class AppSetting(Base):
    __tablename__ = "app_settings"

    key: Mapped[str] = mapped_column(primary_key=True)
    value: Mapped[str]


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(primary_key=True, default=lambda: str(uuid4()))
    device_id: Mapped[str | None] = mapped_column(String, unique=True)
    nickname: Mapped[str]
    email: Mapped[str | None] = mapped_column(String, unique=True)
    password_hash: Mapped[str | None]
    is_guest: Mapped[bool] = mapped_column(default=True)
    xp: Mapped[int] = mapped_column(default=0)
    streak_days: Mapped[int] = mapped_column(default=0)
    daily_goal_target: Mapped[int] = mapped_column(default=2)
    daily_goal_done: Mapped[int] = mapped_column(default=0)
    last_activity_date: Mapped[date | None]
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utc_now)


class Track(Base):
    __tablename__ = "tracks"

    id: Mapped[str] = mapped_column(primary_key=True)
    order: Mapped[int]
    title: Mapped[str]
    subtitle: Mapped[str]
    level: Mapped[str]
    role_focus: Mapped[str]
    accent_color: Mapped[str]
    icon: Mapped[str]

    lessons: Mapped[list["Lesson"]] = relationship(
        order_by=lambda: (Lesson.order, Lesson.id), back_populates="track"
    )


class Lesson(Base):
    __tablename__ = "lessons"

    id: Mapped[str] = mapped_column(primary_key=True)
    track_id: Mapped[str] = mapped_column(ForeignKey("tracks.id"), index=True)
    order: Mapped[int]
    title: Mapped[str]
    subtitle: Mapped[str]
    estimated_minutes: Mapped[int]
    xp_reward: Mapped[int]
    cards: Mapped[list[dict]] = mapped_column(JSON)
    tutor_quick_prompts: Mapped[list[str]] = mapped_column(JSON)

    track: Mapped[Track] = relationship(back_populates="lessons")
    questions: Mapped[list["Question"]] = relationship(
        order_by=lambda: (Question.position, Question.id), back_populates="lesson"
    )


class Question(Base):
    __tablename__ = "questions"

    id: Mapped[str] = mapped_column(primary_key=True)
    lesson_id: Mapped[str] = mapped_column(ForeignKey("lessons.id"), index=True)
    position: Mapped[int]
    type: Mapped[str]
    difficulty: Mapped[str]
    interview_freq: Mapped[str]
    role_tag: Mapped[str]
    prompt: Mapped[str]
    context_snippet: Mapped[str | None]
    options: Mapped[list[dict]] = mapped_column(JSON)
    knowledge_tag: Mapped[str]
    related_terms: Mapped[list[str]] = mapped_column(JSON, default=list)
    correct_option_id: Mapped[str]
    explanation: Mapped[str]
    wrong_option_hints: Mapped[dict[str, str]] = mapped_column(JSON, default=dict)
    interview_answer: Mapped[str | None]
    follow_up: Mapped[str | None]

    lesson: Mapped[Lesson] = relationship(back_populates="questions")


class GlossaryTerm(Base):
    __tablename__ = "glossary_terms"

    id: Mapped[str] = mapped_column(primary_key=True)
    position: Mapped[int]
    term: Mapped[str]
    chinese_name: Mapped[str]
    category: Mapped[str]
    hot_level: Mapped[str]
    one_liner: Mapped[str]
    interview_pitch: Mapped[str]
    interview_trap: Mapped[str]


class LessonProgress(Base):
    __tablename__ = "lesson_progress"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    lesson_id: Mapped[str] = mapped_column(ForeignKey("lessons.id"), primary_key=True)
    reading_done: Mapped[bool] = mapped_column(default=False)
    completed: Mapped[bool] = mapped_column(default=False)
    best_score: Mapped[int | None]


class QuestionStats(Base):
    __tablename__ = "question_stats"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    question_id: Mapped[str] = mapped_column(ForeignKey("questions.id"), primary_key=True)
    answered: Mapped[int]
    correct: Mapped[int]


class MistakeRecord(Base):
    __tablename__ = "mistakes"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    question_id: Mapped[str] = mapped_column(ForeignKey("questions.id"), primary_key=True)
    last_selected_option_id: Mapped[str]
    wrong_count: Mapped[int]
    resolved: Mapped[bool]
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=utc_now)


class MasteredTerm(Base):
    __tablename__ = "mastered_terms"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), primary_key=True)
    term_id: Mapped[str] = mapped_column(ForeignKey("glossary_terms.id"), primary_key=True)


class RuntimeSetting(Base):
    __tablename__ = "runtime_settings"

    key: Mapped[str] = mapped_column(primary_key=True)
    value: Mapped[str]
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=utc_now)
