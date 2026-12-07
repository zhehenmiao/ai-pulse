from concurrent.futures import ThreadPoolExecutor

import pytest

CHECK = "/api/v1/quizzes/check"
SUBMIT = "/api/v1/quizzes/submit"
SPRINT = "/api/v1/quizzes/daily-sprint"
SUMMARY = "/api/v1/me/summary"
MISTAKES = "/api/v1/mistakes"


def answer(question_id="q-tf-1", option_id="A"):
    return {"question_id": question_id, "selected_option_id": option_id}


def test_instant_grade_has_no_side_effects(client, headers, seed, assert_contract):
    question = seed["tracks"][0]["lessons"][0]["questions"][0]
    before = client.get(SUMMARY, headers=headers).json()
    wrong = assert_contract(client.post(CHECK, json=answer(), headers=headers), CHECK, "post")
    correct = assert_contract(client.post(CHECK, json=answer(option_id="B"), headers=headers), CHECK, "post")
    assert not wrong["is_correct"]
    assert wrong["correct_option_id"] == question["correct_option_id"]
    assert wrong["wrong_hint"] == question["wrong_option_hints"]["A"]
    for field in ("explanation", "interview_answer", "follow_up"):
        assert wrong[field] == question[field]
    assert correct["is_correct"]
    assert correct["wrong_hint"] is None
    assert client.get(SUMMARY, headers=headers).json() == before
    assert client.get(MISTAKES, headers=headers).json() == {"mistakes": []}


def test_quiz_xp_completion_best_score_and_mastery(client, headers, seed, assert_contract):
    track = seed["tracks"][0]
    lesson = track["lessons"][0]
    answers = [answer(question["id"], question["correct_option_id"]) for question in lesson["questions"][:5]]
    for index in (0, 1):
        question = lesson["questions"][index]
        answers[index]["selected_option_id"] = next(
            option["id"] for option in question["options"] if option["id"] != question["correct_option_id"]
        )
    payload = {"lesson_id": lesson["id"], "mode": "lesson", "answers": answers}
    first = assert_contract(client.post(SUBMIT, headers=headers, json=payload), SUBMIT, "post")
    assert (first["correct_count"], first["total_count"], first["score_percent"]) == (3, 5, 60)
    assert first["lesson_completed"]
    assert first["xp_awarded"] == lesson["xp_reward"] + 45
    assert [item["question_id"] for item in first["results"]] == [item["question_id"] for item in answers]
    retry = assert_contract(client.post(SUBMIT, headers=headers, json=payload), SUBMIT, "post")
    assert retry["lesson_completed"]
    assert retry["xp_awarded"] == 45
    assert retry["total_xp"] == lesson["xp_reward"] + 90

    fail = client.post(SUBMIT, headers=headers, json={**payload, "answers": answers[:2]}).json()
    assert (fail["score_percent"], fail["xp_awarded"], fail["lesson_completed"]) == (0, 0, False)
    track_status = client.get("/api/v1/tracks", headers=headers).json()["tracks"][0]
    assert track_status["completed_count"] == 1
    assert track_status["lessons"][0]["status"] == "completed"
    assert track_status["lessons"][0]["best_score"] == 60
    summary = assert_contract(client.get(SUMMARY, headers=headers), SUMMARY)
    assert summary["next_recommended_lesson_id"] == track["lessons"][1]["id"]
    assert summary["total_questions_answered"] == 12
    assert summary["completed_lessons_count"] == 1
    assert summary["track_mastery"][0]["accuracy_rate"] == summary["overall_accuracy"] == 0.5
    assert summary["daily_goal_done"] == 3


def test_mistake_review_and_filtered_sprint(client, headers, seed, assert_contract):
    track = seed["tracks"][0]
    lesson = track["lessons"][0]
    question = lesson["questions"][0]
    payload = {"mode": "daily_sprint", "answers": [answer()]}
    for _ in range(2):
        result = client.post(SUBMIT, headers=headers, json=payload).json()
        assert not result["lesson_completed"]
        assert result["score_percent"] == 0
    mistakes = assert_contract(client.get(MISTAKES, headers=headers), MISTAKES)["mistakes"]
    assert len(mistakes) == 1
    mistake = mistakes[0]
    assert mistake["wrong_count"] == 2
    assert mistake["correct_option_id"] == question["correct_option_id"]
    assert mistake["follow_up"] == question["follow_up"]
    default_sprint = assert_contract(client.get(SPRINT, headers=headers), SPRINT)
    assert len(default_sprint["questions"]) == 8
    assert default_sprint["questions"][0]["id"] == question["id"]
    filtered = assert_contract(client.get(SPRINT, headers=headers, params={
        "count": 2, "track_id": track["id"], "role_tag": question["role_tag"], "freq": question["interview_freq"],
    }), SPRINT)
    assert len(filtered["questions"]) == 2
    assert filtered["questions"][0]["id"] == question["id"]
    assert all(item["role_tag"] == question["role_tag"] and item["interview_freq"] == question["interview_freq"]
               for item in filtered["questions"])
    assert client.get(SPRINT, headers=headers, params={"role_tag": "unknown"}).json()["questions"] == []
    assert client.get(SPRINT, headers=headers, params={"count": 21}).status_code == 422
    assert client.get(SPRINT, headers=headers, params={"freq": "基础"}).status_code == 422

    reviewed = client.post(SUBMIT, headers=headers, json={
        "mode": "mistake_review", "answers": [answer(option_id=question["correct_option_id"])],
    }).json()
    assert reviewed["xp_awarded"] == 15
    assert not reviewed["lesson_completed"]
    assert client.get(MISTAKES, headers=headers).json() == {"mistakes": []}
    assert client.get(SUMMARY, headers=headers).json()["unresolved_mistakes_count"] == 0
    client.post(SUBMIT, headers=headers, json=payload).raise_for_status()
    assert client.get(MISTAKES, headers=headers).json()["mistakes"][0]["wrong_count"] == 3


@pytest.mark.parametrize("mode", ["lesson", "role_drill"])
def test_optional_lesson_id_and_role_drill(client, headers, mode):
    response = client.post(SUBMIT, headers=headers, json={"mode": mode, "answers": [answer(option_id="B")]})
    assert response.status_code == 200
    assert response.json()["lesson_completed"] == (mode == "lesson")


@pytest.mark.parametrize(
    "answers,lesson_id,status",
    [
        ([], None, 422),
        ([answer(), answer(option_id="B")], None, 422),
        ([answer(), answer("unknown")], None, 404),
        ([answer(option_id="wrong-option")], None, 422),
        ([answer()], "lesson-rope-norm-moe", 422),
        ([answer()], "missing-lesson", 404),
    ],
)
def test_invalid_submissions_leave_state_unchanged(client, headers, assert_contract, answers, lesson_id, status):
    original = client.get(SUMMARY, headers=headers).json()
    response = client.post(SUBMIT, headers=headers, json={"mode": "lesson", "lesson_id": lesson_id, "answers": answers})
    assert_contract(response, SUBMIT, "post", status)
    assert client.get(SUMMARY, headers=headers).json() == original


def test_unknown_question_and_option_on_check(client, headers, assert_contract):
    assert_contract(client.post(CHECK, headers=headers, json=answer("unknown")), CHECK, "post", 404)
    assert_contract(client.post(CHECK, headers=headers, json=answer(option_id="unknown")), CHECK, "post", 422)


def test_concurrent_lesson_submissions_award_bonus_once(client, headers, seed):
    reward = seed["tracks"][0]["lessons"][0]["xp_reward"]
    payload = {"mode": "lesson", "answers": [answer(option_id="B")]}
    with ThreadPoolExecutor(max_workers=4) as pool:
        responses = list(pool.map(lambda _: client.post(SUBMIT, headers=headers, json=payload), range(4)))
    assert {response.status_code for response in responses} == {200}
    assert sorted(response.json()["xp_awarded"] for response in responses) == [15, 15, 15, reward + 15]
    summary = client.get(SUMMARY, headers=headers).json()
    assert summary["user"]["xp"] == reward + 60
    assert summary["total_questions_answered"] == 4
