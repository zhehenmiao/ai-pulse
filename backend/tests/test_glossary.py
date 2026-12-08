from conftest import auth_headers

GLOSSARY = "/api/v1/glossary"
MASTER = GLOSSARY + "/{term_id}/master"
SUMMARY = "/api/v1/me/summary"


def test_glossary_filters_match_seed_and_openapi_enum(client, headers, seed, assert_contract):
    response = assert_contract(client.get(GLOSSARY, headers=headers), GLOSSARY)
    assert response["total_count"] == len(response["terms"]) == len(seed["glossary"]) == 100
    assert response["mastered_count"] == 0
    for actual, original in zip(response["terms"], seed["glossary"], strict=True):
        expected = {**original, "mastered": False}
        if original["id"] == "term-cosine-similarity":
            expected["hot_level"] = "高频"
        assert actual == expected

    term = seed["glossary"][0]
    for q in (" tRaNsFoRmEr ", term["chinese_name"], term["one_liner"][5:20]):
        filtered = assert_contract(client.get(GLOSSARY, headers=headers, params={
            "q": q, "category": term["category"],
        }), GLOSSARY)
        assert filtered["total_count"] == 100
        assert term["id"] in {item["id"] for item in filtered["terms"]}
        assert all(item["category"] == term["category"] for item in filtered["terms"])
    assert client.get(GLOSSARY, headers=headers, params={"category": "原理"}).json()["terms"] == []
    literal_matches = client.get(GLOSSARY, headers=headers, params={"q": "%"}).json()["terms"]
    assert [term["id"] for term in literal_matches] == [
        term["id"]
        for term in seed["glossary"]
        if any("%" in term[field] for field in ("term", "chinese_name", "one_liner"))
    ]


def test_toggle_mastered_is_per_user_and_reflected_in_summary(client, headers, assert_contract):
    term_id = "term-transformer"
    path = MASTER.format(term_id=term_id)
    mastered = assert_contract(client.post(path, headers=headers), MASTER, "post")
    assert mastered == {"term_id": term_id, "mastered": True, "mastered_count": 1}
    summary = client.get(SUMMARY, headers=headers).json()
    assert (summary["mastered_terms_count"], summary["total_terms_count"]) == (1, 100)
    filtered = client.get(GLOSSARY, headers=headers, params={"category": "主流技术栈"}).json()
    assert filtered["mastered_count"] == 1
    assert not any(term["mastered"] for term in filtered["terms"])

    second = client.post("/api/v1/auth/guest").json()
    other = client.get(GLOSSARY, params={"q": "Transformer"}, headers=auth_headers(second["access_token"])).json()
    assert other["mastered_count"] == 0
    assert not any(term["mastered"] for term in other["terms"])
    unmastered = assert_contract(client.post(path, headers=headers), MASTER, "post")
    assert unmastered == {"term_id": term_id, "mastered": False, "mastered_count": 0}
    assert client.get(SUMMARY, headers=headers).json()["mastered_terms_count"] == 0
    assert_contract(client.post(MASTER.format(term_id="unknown"), headers=headers), MASTER, "post", 404)
