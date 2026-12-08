from concurrent.futures import ThreadPoolExecutor
from datetime import date, timedelta

from fastapi.testclient import TestClient
from sqlalchemy import func, select

from app.main import create_app
from app.models import GlossaryTerm, Lesson, Question, Track
from app.services.progress import learning_day
from conftest import auth_headers

LESSON = "/api/v1/lessons/lesson-transformer-flash"


def test_curriculum_matches_entire_seed(client, headers, seed, assert_contract):
    tracks_path = "/api/v1/tracks"
    tracks = assert_contract(client.get(tracks_path, headers=headers), tracks_path)["tracks"]
    assert [track["id"] for track in tracks] == [track["id"] for track in seed["tracks"]]
    for track, seeded_track in zip(tracks, seed["tracks"], strict=True):
        assert track["completed_count"] == 0
        assert track["total_count"] == len(seeded_track["lessons"])
        for lesson, seeded_lesson in zip(track["lessons"], seeded_track["lessons"], strict=True):
            assert lesson["id"] == seeded_lesson["id"]
            assert lesson["status"] == "available"
            assert lesson["best_score"] is None
            path = f"/api/v1/lessons/{lesson['id']}"
            detail = assert_contract(client.get(path, headers=headers), "/api/v1/lessons/{lesson_id}")
            assert detail["question_count"] == len(seeded_lesson["questions"])
            assert detail["tutor_quick_prompts"] == seeded_lesson["tutor_quick_prompts"]
            assert [{key: value for key, value in card.items() if value is not None} for card in detail["cards"]] == (
                seeded_lesson["cards"]
            )
            quiz = assert_contract(client.get(path + "/quiz", headers=headers), "/api/v1/lessons/{lesson_id}/quiz")
            assert [question["id"] for question in quiz["questions"]] == [
                question["id"] for question in seeded_lesson["questions"]
            ]
            for public, seeded in zip(quiz["questions"], seeded_lesson["questions"], strict=True):
                assert public["options"] == seeded["options"]
                assert public["related_terms"] == seeded["related_terms"]
                assert {"correct_option_id", "explanation", "wrong_option_hints", "interview_answer", "follow_up"}.isdisjoint(public)


def test_activity_and_streak_across_days(client, headers, assert_contract):
    day = date(2026, 12, 6)
    client.app.dependency_overrides[learning_day] = lambda: day
    complete_path = "/api/v1/lessons/{lesson_id}/complete"
    summary_path = "/api/v1/me/summary"
    first = assert_contract(client.post(LESSON + "/complete", headers=headers), complete_path, "post")
    repeat = assert_contract(client.post(LESSON + "/complete", headers=headers), complete_path, "post")
    assert (first["status"], first["xp_awarded"], first["streak_days"]) == ("reading_done", 20, 1)
    assert (repeat["xp_awarded"], repeat["total_xp"], repeat["streak_days"]) == (0, 20, 1)
    summary = assert_contract(client.get(summary_path, headers=headers), summary_path)
    assert (summary["daily_goal_done"], summary["daily_goal_target"], summary["completed_lessons_count"]) == (1, 2, 0)

    day += timedelta(days=1)
    assert client.get(summary_path, headers=headers).json()["daily_goal_done"] == 0
    submit = "/api/v1/quizzes/submit"
    payload = {"mode": "daily_sprint", "answers": [{"question_id": "q-tf-1", "selected_option_id": "A"}]}
    assert client.post(submit, headers=headers, json=payload).json()["streak_days"] == 2
    assert client.post(submit, headers=headers, json=payload).json()["streak_days"] == 2
    assert client.get(summary_path, headers=headers).json()["daily_goal_done"] == 2
    day += timedelta(days=2)
    assert client.post(submit, headers=headers, json=payload).json()["streak_days"] == 1
    assert client.get(summary_path, headers=headers).json()["daily_goal_done"] == 1


def test_concurrent_first_read_awards_once(client, headers):
    with ThreadPoolExecutor(max_workers=4) as pool:
        responses = list(pool.map(lambda _: client.post(LESSON + "/complete", headers=headers), range(4)))
    assert {response.status_code for response in responses} == {200}
    assert sorted(response.json()["xp_awarded"] for response in responses) == [0, 0, 0, 20]
    assert client.get("/api/v1/me/summary", headers=headers).json()["daily_goal_done"] == 1


def test_restart_upserts_seed_without_erasing_user_state(settings, seed):
    summary_path = "/api/v1/me/summary"
    with TestClient(create_app(settings)) as client:
        guest = client.post("/api/v1/auth/guest", json={"device_id": "persist"}).json()
        headers = auth_headers(guest["access_token"])
        client.post(LESSON + "/complete", headers=headers).raise_for_status()
        client.post("/api/v1/glossary/term-transformer/master", headers=headers).raise_for_status()
        client.post("/api/v1/quizzes/submit", headers=headers, json={
            "mode": "daily_sprint", "answers": [{"question_id": "q-tf-1", "selected_option_id": "A"}],
        }).raise_for_status()
        original = client.get(summary_path, headers=headers).json()
        with client.app.state.sessions.begin() as db:
            db.get(Track, "track-llm-arch").title = "old track title"
            db.get(Lesson, "lesson-transformer-flash").title = "old lesson title"
            db.get(Question, "q-tf-1").explanation = "old explanation"
            db.get(GlossaryTerm, "term-transformer").one_liner = "old definition"

    with TestClient(create_app(settings)) as client:
        assert client.get(summary_path, headers=headers).json() == original
        seeded_track = seed["tracks"][0]
        track = client.get("/api/v1/tracks", headers=headers).json()["tracks"][0]
        assert track["title"] == seeded_track["title"]
        assert track["lessons"][0]["title"] == seeded_track["lessons"][0]["title"]
        assert client.get(LESSON, headers=headers).json()["status"] == "reading_done"
        mistakes = client.get("/api/v1/mistakes", headers=headers).json()["mistakes"]
        assert mistakes[0]["explanation"] == seeded_track["lessons"][0]["questions"][0]["explanation"]
        assert mistakes[0]["wrong_count"] == 1
        term = client.get("/api/v1/glossary", headers=headers, params={"q": "Transformer"}).json()["terms"][0]
        assert term["one_liner"] == seed["glossary"][0]["one_liner"]
        assert term["mastered"]
        with client.app.state.sessions() as db:
            counts = [db.scalar(select(func.count()).select_from(model)) for model in (Track, Lesson, Question, GlossaryTerm)]
        assert counts == [8, 16, 105, 100]
