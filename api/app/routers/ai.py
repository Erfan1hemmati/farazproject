from fastapi import APIRouter, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import selectinload

from app import models as m
from app import schemas as s
from app.core.deps import CurrentUser, DbSession
from app.serializers import conversation_out
from app.services.ai import generate_reply

router = APIRouter(prefix="/ai", tags=["ai"])


@router.post("/chat", response_model=s.ChatOut)
async def chat(payload: s.ChatIn, user: CurrentUser, db: DbSession) -> s.ChatOut:
    message_text = payload.message.strip()
    if not message_text:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="پیام خالی است.")

    conversation: m.AiConversation | None = None
    if payload.conversation_id:
        conversation = (
            await db.execute(
                select(m.AiConversation)
                .where(
                    m.AiConversation.id == payload.conversation_id,
                    m.AiConversation.user_id == user.id,
                )
                .options(selectinload(m.AiConversation.messages))
            )
        ).scalar_one_or_none()
        if conversation is None:
            raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گفتگو یافت نشد.")
    if conversation is None:
        conversation = m.AiConversation(
            user_id=user.id,
            title=message_text[:60],
        )
        db.add(conversation)
        await db.flush()

    user_message = m.AiMessage(
        conversation_id=conversation.id,
        role="user",
        content=message_text,
        mode="live",
    )
    db.add(user_message)
    await db.flush()

    history_rows = (
        await db.execute(
            select(m.AiMessage)
            .where(m.AiMessage.conversation_id == conversation.id)
            .order_by(m.AiMessage.created_at.desc())
            .limit(12)
        )
    ).scalars().all()
    history = [
        {"role": msg.role, "content": msg.content}
        for msg in reversed(history_rows)
        if msg.role in ("user", "assistant")
    ]

    text, mode = await generate_reply(history, message_text)

    assistant_message = m.AiMessage(
        conversation_id=conversation.id,
        role="assistant",
        content=text,
        mode=mode,
    )
    db.add(assistant_message)
    if conversation.title == "گفتگوی جدید":
        conversation.title = message_text[:60]
    conversation.updated_at = m.utcnow()
    await db.commit()
    await db.refresh(assistant_message)

    return s.ChatOut(
        conversation_id=conversation.id,
        message=s.ChatMessageOut.model_validate(assistant_message),
        mode=mode,
    )


@router.get("/conversations", response_model=s.Page[s.ConversationOut])
async def list_conversations(user: CurrentUser, db: DbSession) -> s.Page[s.ConversationOut]:
    rows = (
        await db.execute(
            select(m.AiConversation)
            .where(m.AiConversation.user_id == user.id)
            .order_by(m.AiConversation.updated_at.desc())
            .limit(50)
        )
    ).scalars().all()
    items = [conversation_out(c, with_messages=False) for c in rows]
    return s.Page(items=items, total=len(items), page=1, page_size=max(len(items), 1), has_more=False)


@router.get("/conversations/{conversation_id}", response_model=s.ConversationOut)
async def get_conversation(conversation_id: str, user: CurrentUser, db: DbSession) -> s.ConversationOut:
    conversation = (
        await db.execute(
            select(m.AiConversation)
            .where(
                m.AiConversation.id == conversation_id,
                m.AiConversation.user_id == user.id,
            )
            .options(selectinload(m.AiConversation.messages))
        )
    ).scalar_one_or_none()
    if conversation is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="گفتگو یافت نشد.")
    return conversation_out(conversation)
