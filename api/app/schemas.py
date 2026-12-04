from datetime import datetime
from typing import Generic, TypeVar

from pydantic import BaseModel, ConfigDict, Field

T = TypeVar("T")


class Page(BaseModel, Generic[T]):
    items: list[T]
    total: int
    page: int
    page_size: int
    has_more: bool


class OrmModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ------------------------------------------------------------------ AUTH
class SendOtpIn(BaseModel):
    mobile: str
    purpose: str = Field(default="login", pattern="^(login|register)$")


class RegisterStartIn(BaseModel):
    first_name: str = Field(min_length=2, max_length=80)
    last_name: str = Field(min_length=2, max_length=80)
    mobile: str
    city: str = Field(min_length=2, max_length=80)
    interests: list[str] = []


class ProfileIn(BaseModel):
    first_name: str = Field(min_length=2, max_length=80)
    last_name: str = Field(min_length=2, max_length=80)
    mobile: str
    city: str = ""
    interests: list[str] = []


class VerifyOtpIn(BaseModel):
    mobile: str
    code: str = Field(min_length=4, max_length=8)
    purpose: str = Field(default="login", pattern="^(login|register)$")
    profile: ProfileIn | None = None


class RefreshIn(BaseModel):
    refresh_token: str


class LogoutIn(BaseModel):
    refresh_token: str | None = None


class UserOut(OrmModel):
    id: str
    first_name: str
    last_name: str
    mobile: str
    city: str = ""
    avatar_url: str | None = None
    role: str = "user"
    verified: bool = True
    interests: list[str] = []
    bio: str = ""
    stats: dict[str, int] = {}
    created_at: datetime | None = None


class AuthOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserOut


class OtpOut(BaseModel):
    mobile: str
    expires_in: int
    is_new_user: bool = False
    dev_code: str | None = None


class UserUpdateIn(BaseModel):
    first_name: str | None = Field(default=None, min_length=2, max_length=80)
    last_name: str | None = Field(default=None, min_length=2, max_length=80)
    city: str | None = Field(default=None, max_length=80)
    interests: list[str] | None = None
    bio: str | None = Field(default=None, max_length=1000)
    avatar_url: str | None = Field(default=None, max_length=500)


# ------------------------------------------------------------------ JOBS
class JobOut(OrmModel):
    id: str
    title: str
    company_name: str
    company_logo_url: str | None = None
    cover_image_url: str | None = None
    category: str = ""
    location: str = ""
    employment_type: str = ""
    experience_level: str = ""
    salary: str = "توافقی"
    description: str = ""
    company_about: str = ""
    responsibilities: list[str] = []
    requirements: list[str] = []
    benefits: list[str] = []
    deadline: datetime | None = None
    created_at: datetime | None = None
    remote: bool = False
    source_name: str = ""
    source_url: str | None = None
    is_external: bool = False
    is_saved: bool = False
    has_applied: bool = False
    applicant_count: int = 0


class ApplyIn(BaseModel):
    cover_letter: str = Field(default="", max_length=4000)


class ToggleOut(BaseModel):
    ok: bool = True
    saved: bool | None = None
    liked: bool | None = None
    message: str | None = None


# -------------------------------------------------------------- EDUCATION
class LessonOut(OrmModel):
    id: str
    title: str
    description: str = ""
    video_url: str | None = None
    duration_minutes: int = 0
    is_preview: bool = False


class CourseOut(OrmModel):
    id: str
    title: str
    category: str = ""
    instructor: str = ""
    instructor_bio: str = ""
    instructor_avatar_url: str | None = None
    duration_minutes: int = 0
    level: str = ""
    rating: float = 0
    students_count: int = 0
    cover_image_url: str | None = None
    description: str = ""
    objectives: list[str] = []
    price_label: str = "رایگان"
    price_toman: int = 0
    is_free: bool = True
    lessons: list[LessonOut] = []
    enrolled: bool = False
    progress: int = 0


class ArticleOut(OrmModel):
    id: str
    title: str
    summary: str = ""
    content: str = ""
    category: str = ""
    cover_image_url: str | None = None
    author: str = ""
    published_at: datetime | None = None
    reading_minutes: int = 4
    bookmarked: bool = False


class VideoOut(OrmModel):
    id: str
    title: str
    description: str = ""
    duration_minutes: int = 0
    category: str = ""
    cover_image_url: str | None = None
    video_url: str | None = None


class LibraryOut(OrmModel):
    id: str
    title: str
    author: str = ""
    description: str = ""
    format: str = "PDF"
    pages: int = 0
    cover_image_url: str | None = None
    category: str = ""
    download_url: str | None = None


# ------------------------------------------------------------ COMPETITIONS
class TimelineStepOut(BaseModel):
    title: str
    date: datetime | None = None
    description: str = ""


class CompetitionOut(OrmModel):
    id: str
    title: str
    organizer: str = ""
    prize: str = ""
    deadline: datetime | None = None
    participation_type: str = ""
    status: str = "open"
    category: str = ""
    cover_image_url: str | None = None
    description: str = ""
    rules: list[str] = []
    requirements: list[str] = []
    timeline: list[dict] = []
    rewards: list[str] = []
    registered: bool = False
    registration_count: int = 0


# ----------------------------------------------------------------- IDEAS
class IdeaAuthorOut(BaseModel):
    id: str
    name: str
    avatar_url: str | None = None
    city: str = ""


class IdeaCommentOut(BaseModel):
    id: str
    author_name: str
    author_avatar_url: str | None = None
    content: str
    created_at: datetime | None = None


class IdeaOut(OrmModel):
    id: str
    title: str
    summary: str = ""
    description: str = ""
    problem: str = ""
    solution: str = ""
    impact: str = ""
    resources: str = ""
    category: str = ""
    city: str = ""
    cover_image_url: str | None = None
    author: IdeaAuthorOut
    like_count: int = 0
    comment_count: int = 0
    liked: bool = False
    saved: bool = False
    collaboration_open: bool = True
    created_at: datetime | None = None
    comments: list[IdeaCommentOut] = []


class IdeaCreateIn(BaseModel):
    title: str = Field(min_length=5, max_length=240)
    summary: str = Field(default="", max_length=1000)
    description: str = Field(default="", max_length=8000)
    problem: str = Field(default="", max_length=5000)
    solution: str = Field(default="", max_length=5000)
    impact: str = Field(default="", max_length=5000)
    resources: str = Field(default="", max_length=3000)
    category: str = Field(default="فناوری", max_length=80)
    city: str = Field(default="", max_length=80)
    cover_image_url: str | None = None
    image_urls: list[str] = []
    collaboration_open: bool = True


class IdeaUpdateIn(BaseModel):
    title: str | None = Field(default=None, min_length=5, max_length=240)
    summary: str | None = None
    problem: str | None = None
    solution: str | None = None
    impact: str | None = None
    resources: str | None = None
    category: str | None = None
    collaboration_open: bool | None = None


class CommentIn(BaseModel):
    content: str = Field(min_length=1, max_length=2000)


class CollaborateIn(BaseModel):
    message: str = Field(default="", max_length=2000)


# ------------------------------------------------------------------ CITY
class ReportStatusOut(BaseModel):
    status: str
    note: str = ""
    created_at: datetime | None = None


class ReportOut(OrmModel):
    id: str
    tracking_code: str
    title: str
    category: str
    description: str = ""
    latitude: float
    longitude: float
    address: str = ""
    image_urls: list[str] = []
    status: str = "submitted"
    created_at: datetime | None = None
    updated_at: datetime | None = None
    timeline: list[ReportStatusOut] = []
    is_mine: bool = False


class ReportCreateIn(BaseModel):
    title: str = Field(default="", max_length=200)
    category: str = Field(min_length=2, max_length=80)
    description: str = Field(default="", max_length=4000)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    address: str = Field(default="", max_length=240)
    image_urls: list[str] = []


class ReportStatusIn(BaseModel):
    status: str = Field(pattern="^(submitted|under_review|referred|in_progress|resolved|rejected)$")
    note: str = Field(default="", max_length=2000)


# ------------------------------------------------------------------ NEWS
class NewsOut(OrmModel):
    id: str
    title: str
    summary: str = ""
    content: str = ""
    category: str = ""
    cover_image_url: str | None = None
    author: str = ""
    published_at: datetime | None = None
    reading_minutes: int = 4
    featured: bool = False
    source_name: str = ""
    source_url: str | None = None
    bookmarked: bool = False


# -------------------------------------------------------------- SERVICES
class ServiceOut(OrmModel):
    id: str
    name: str
    slug: str = ""
    category: str = ""
    description: str = ""
    icon: str = "apps"
    requirements: list[str] = []
    instructions: list[str] = []
    contact: str = ""
    action_label: str = "درخواست خدمت"
    cover_image_url: str | None = None


class ServiceRequestIn(BaseModel):
    note: str = Field(default="", max_length=2000)


class ServiceRequestOut(BaseModel):
    ok: bool = True
    tracking_code: str
    status: str = "submitted"


# --------------------------------------------------------- NOTIFICATIONS
class NotificationOut(OrmModel):
    id: str
    title: str
    body: str = ""
    category: str = "system"
    read: bool = False
    created_at: datetime | None = None


# -------------------------------------------------------------------- AI
class ChatIn(BaseModel):
    message: str = Field(min_length=1, max_length=4000)
    conversation_id: str | None = None


class ChatMessageOut(OrmModel):
    id: str
    role: str
    content: str
    mode: str = "live"
    created_at: datetime | None = None


class ConversationOut(OrmModel):
    id: str
    title: str
    created_at: datetime | None = None
    updated_at: datetime | None = None
    messages: list[ChatMessageOut] = []


class ChatOut(BaseModel):
    conversation_id: str
    message: ChatMessageOut
    mode: str


# ------------------------------------------------------------------ HOME
class HomeFeedOut(BaseModel):
    featured_jobs: list[JobOut]
    featured_competition: CompetitionOut | None = None
    latest_news: list[NewsOut]
    featured_courses: list[CourseOut]
    featured_ideas: list[IdeaOut]
    unread_notifications: int = 0


class OkOut(BaseModel):
    ok: bool = True
    message: str | None = None


class UploadOut(BaseModel):
    url: str
