import json
from pathlib import Path

from sqlalchemy.dialects.sqlite import insert
from sqlalchemy.engine import Connection

from .config import SEED_FILE
from .models import GlossaryTerm, Lesson, Question, Track


def upsert(connection: Connection, model, rows: list[dict]) -> None:
    if not rows:
        return
    table = model.__table__
    statement = insert(table)
    connection.execute(
        statement.on_conflict_do_update(
            index_elements=[table.c.id],
            set_={name: statement.excluded[name] for name in rows[0] if name != "id"},
        ),
        rows,
    )


def import_seed(connection: Connection, path: Path = SEED_FILE) -> None:
    seed = json.loads(path.read_text(encoding="utf-8"))
    tracks, lessons, questions, glossary = [], [], [], []
    for track in seed["tracks"]:
        tracks.append({key: value for key, value in track.items() if key != "lessons"})
        for lesson in track["lessons"]:
            fields = {key: value for key, value in lesson.items() if key != "questions"}
            lessons.append(dict(fields, track_id=track["id"]))
            for position, question in enumerate(lesson["questions"]):
                questions.append({
                    "context_snippet": None,
                    "related_terms": [],
                    "wrong_option_hints": {},
                    "interview_answer": None,
                    "follow_up": None,
                    **question,
                    "lesson_id": lesson["id"],
                    "position": position,
                })

    for position, term in enumerate(seed["glossary"]):
        fields = dict(term, position=position)
        if term["id"] == "term-cosine-similarity" and term["hot_level"] == "基础":
            fields["hot_level"] = "高频"
        glossary.append(fields)

    upsert(connection, Track, tracks)
    upsert(connection, Lesson, lessons)
    upsert(connection, Question, questions)
    upsert(connection, GlossaryTerm, glossary)
