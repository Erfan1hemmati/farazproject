from tests.conftest import auth


async def test_jobs_listing_filters_and_bookmarks(client, demo_token):
    listing = await client.get("/api/v1/jobs", headers=auth(demo_token))
    assert listing.status_code == 200
    body = listing.json()
    assert body["total"] >= 8
    assert len(body["items"]) > 0

    search = await client.get(
        "/api/v1/jobs", params={"search": "Flutter"}, headers=auth(demo_token)
    )
    assert search.status_code == 200
    assert any("Flutter" in item["title"] for item in search.json()["items"])

    category = await client.get(
        "/api/v1/jobs", params={"category": "دورکاری"}, headers=auth(demo_token)
    )
    assert category.status_code == 200
    assert all(
        item["remote"] or item["location"] == "دورکاری" or item["category"] == "دورکاری"
        for item in category.json()["items"]
    )

    job_id = body["items"][0]["id"]
    detail = await client.get(f"/api/v1/jobs/{job_id}", headers=auth(demo_token))
    assert detail.status_code == 200
    assert detail.json()["title"]

    first = await client.post(f"/api/v1/jobs/{job_id}/bookmark", headers=auth(demo_token))
    assert first.status_code == 200
    second = await client.post(f"/api/v1/jobs/{job_id}/bookmark", headers=auth(demo_token))
    assert second.status_code == 200
    assert first.json()["saved"] != second.json()["saved"]

    applied = await client.post(
        f"/api/v1/jobs/{job_id}/apply", json={"cover_letter": "سلام"}, headers=auth(demo_token)
    )
    assert applied.status_code == 200
    duplicate = await client.post(
        f"/api/v1/jobs/{job_id}/apply", json={"cover_letter": "دوباره"}, headers=auth(demo_token)
    )
    assert duplicate.status_code == 409


async def test_courses_and_education_flow(client, demo_token):
    courses = await client.get("/api/v1/courses", headers=auth(demo_token))
    assert courses.status_code == 200
    assert courses.json()["total"] >= 8
    course_id = courses.json()["items"][0]["id"]

    detail = await client.get(f"/api/v1/courses/{course_id}", headers=auth(demo_token))
    assert detail.status_code == 200
    assert len(detail.json()["lessons"]) >= 4

    enrolled = await client.post(f"/api/v1/courses/{course_id}/enroll", headers=auth(demo_token))
    assert enrolled.status_code in (200, 409)

    articles = await client.get("/api/v1/articles", headers=auth(demo_token))
    assert articles.status_code == 200
    assert articles.json()["total"] >= 8
    article_id = articles.json()["items"][0]["id"]
    article = await client.get(f"/api/v1/articles/{article_id}", headers=auth(demo_token))
    assert article.status_code == 200
    assert article.json()["content"]

    library = await client.get("/api/v1/education/library", headers=auth(demo_token))
    assert library.status_code == 200
    assert len(library.json()["items"]) >= 6

    videos = await client.get("/api/v1/videos", headers=auth(demo_token))
    assert videos.status_code == 200
    assert len(videos.json()["items"]) >= 6


async def test_competition_registration(client, demo_token):
    comps = await client.get("/api/v1/competitions", headers=auth(demo_token))
    assert comps.status_code == 200
    assert comps.json()["total"] >= 5
    comp_id = comps.json()["items"][0]["id"]
    first = await client.post(
        f"/api/v1/competitions/{comp_id}/register", headers=auth(demo_token)
    )
    assert first.status_code in (200, 409)
    detail = await client.get(f"/api/v1/competitions/{comp_id}", headers=auth(demo_token))
    assert detail.status_code == 200
    assert detail.json()["registration_count"] >= 1


async def test_idea_lifecycle(client, demo_token):
    created = await client.post(
        "/api/v1/ideas",
        headers=auth(demo_token),
        json={
            "title": "ایده آزمایشی برای پوشش تست",
            "summary": "خلاصه",
            "problem": "مسئله آزمایشی",
            "solution": "راهکار آزمایشی",
            "impact": "تأثیر آزمایشی",
            "category": "فناوری",
            "city": "تهران",
        },
    )
    assert created.status_code == 201
    idea = created.json()
    assert idea["author"]["name"]
    idea_id = idea["id"]

    liked = await client.post(f"/api/v1/ideas/{idea_id}/like", headers=auth(demo_token))
    assert liked.status_code == 200
    assert liked.json()["liked"] is True

    commented = await client.post(
        f"/api/v1/ideas/{idea_id}/comments",
        json={"content": "نظر آزمایشی"},
        headers=auth(demo_token),
    )
    assert commented.status_code == 200
    assert commented.json()["content"] == "نظر آزمایشی"

    detail = await client.get(f"/api/v1/ideas/{idea_id}", headers=auth(demo_token))
    assert detail.status_code == 200
    assert detail.json()["comment_count"] >= 1
    assert len(detail.json()["comments"]) >= 1

    mine = await client.get("/api/v1/ideas", params={"mine": True}, headers=auth(demo_token))
    assert mine.status_code == 200
    assert any(item["id"] == idea_id for item in mine.json()["items"])

    self_collab = await client.post(
        f"/api/v1/ideas/{idea_id}/collaborate",
        json={"message": "خودم"},
        headers=auth(demo_token),
    )
    assert self_collab.status_code == 400


async def test_news_and_services(client, demo_token):
    news = await client.get("/api/v1/news", headers=auth(demo_token))
    assert news.status_code == 200
    assert news.json()["total"] >= 8
    featured = news.json()["items"][0]
    detail = await client.get(f"/api/v1/news/{featured['id']}", headers=auth(demo_token))
    assert detail.status_code == 200
    assert detail.json()["title"] == featured["title"]

    services = await client.get("/api/v1/services", headers=auth(demo_token))
    assert services.status_code == 200
    assert services.json()["total"] >= 8
    service_id = services.json()["items"][0]["id"]
    requested = await client.post(
        f"/api/v1/services/{service_id}/request",
        json={"note": "درخواست تست"},
        headers=auth(demo_token),
    )
    assert requested.status_code == 200
    assert requested.json()["tracking_code"].startswith("SRV-")


async def test_home_feed_and_notifications(client, demo_token):
    feed = await client.get("/api/v1/home/feed", headers=auth(demo_token))
    assert feed.status_code == 200
    data = feed.json()
    assert len(data["featured_jobs"]) > 0
    assert data["featured_competition"] is not None
    assert len(data["latest_news"]) > 0
    assert len(data["featured_courses"]) > 0
    assert len(data["featured_ideas"]) > 0

    notifications = await client.get("/api/v1/notifications", headers=auth(demo_token))
    assert notifications.status_code == 200
    items = notifications.json()["items"]
    assert len(items) >= 10
    unread = [n for n in items if not n["read"]]
    if unread:
        read = await client.patch(
            f"/api/v1/notifications/{unread[0]['id']}/read", headers=auth(demo_token)
        )
        assert read.status_code == 200
    all_read = await client.post("/api/v1/notifications/read-all", headers=auth(demo_token))
    assert all_read.status_code == 200
