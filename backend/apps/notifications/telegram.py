import logging
import threading
from typing import Iterable

import requests
from django.conf import settings

logger = logging.getLogger(__name__)

TELEGRAM_API_BASE = "https://api.telegram.org"


def _get_telegram_creds() -> tuple[str, str]:
    try:
        from apps.accounts.models import WorkspaceSettings

        ws = WorkspaceSettings.get_solo()
        return ws.effective_telegram_token, ws.effective_telegram_chat_id
    except Exception:
        return (
            getattr(settings, "TELEGRAM_BOT_TOKEN", "").strip(),
            getattr(settings, "TELEGRAM_GROUP_CHAT_ID", "").strip(),
        )


def is_telegram_configured() -> bool:
    token, _ = _get_telegram_creds()
    return bool(token)


def send_telegram_message_sync(
    chat_id: str,
    text: str,
    parse_mode: str | None = None,
    timeout: int = 10,
) -> tuple[bool, str]:
    """
    Synchronously send a Telegram Bot message.
    Silently no-ops when TELEGRAM_BOT_TOKEN or chat_id is unset.
    Returns (success, detail_message).
    """
    token, _ = _get_telegram_creds()
    if not token:
        logger.debug("Telegram notification skipped: TELEGRAM_BOT_TOKEN is not configured.")
        return False, "TELEGRAM_BOT_TOKEN is not configured."

    target_chat = (chat_id or "").strip()
    if not target_chat:
        logger.debug("Telegram notification skipped: chat_id is empty.")
        return False, "Target Telegram chat_id is not configured."

    # Telegram limit is 4096 chars per message; chunk cleanly if longer
    chunks = _split_message(text, max_len=4000)
    url = f"{TELEGRAM_API_BASE}/bot{token}/sendMessage"

    try:
        for chunk in chunks:
            payload = {
                "chat_id": target_chat,
                "text": chunk,
                "disable_web_page_preview": True,
            }
            if parse_mode:
                payload["parse_mode"] = parse_mode
            resp = requests.post(url, json=payload, timeout=timeout)
            if not resp.ok:
                logger.warning(
                    "Telegram API returned %s for chat %s: %s",
                    resp.status_code,
                    target_chat,
                    resp.text[:300],
                )
                return False, f"Telegram API error ({resp.status_code}): {resp.text[:200]}"
        return True, "Sent successfully."
    except requests.RequestException as exc:
        logger.warning("Telegram request failed for chat %s: %s", target_chat, exc)
        return False, str(exc)


def send_telegram_async(
    chat_ids: str | Iterable[str],
    text: str,
    parse_mode: str | None = None,
) -> None:
    """
    Dispatch Telegram notifications in a non-blocking daemon background thread.
    No-ops immediately if TELEGRAM_BOT_TOKEN is not set.
    """
    if not is_telegram_configured():
        return

    if isinstance(chat_ids, str):
        targets = [chat_ids.strip()] if chat_ids.strip() else []
    else:
        targets = list({c.strip() for c in chat_ids if c and c.strip()})

    if not targets:
        return

    def _worker():
        for cid in targets:
            send_telegram_message_sync(cid, text, parse_mode=parse_mode)

    thread = threading.Thread(target=_worker, name="telegram-dispatcher", daemon=True)
    thread.start()


def notify_project_update(update) -> None:
    """
    Triggered on new ProjectUpdate when update_type is ISSUE, PARTS_REQUEST, or MILESTONE.
    Sends an alert to the configured Telegram group.
    """
    token, group_id = _get_telegram_creds()
    if not group_id or not token:
        return

    icons = {
        "ISSUE": "⚠️ ISSUE / عطل أو مشكلة",
        "PARTS_REQUEST": "📦 PARTS REQUEST / طلب قطع غيار",
        "MILESTONE": "🏁 MILESTONE / إنجاز رئيسي",
    }
    badge = icons.get(update.update_type)
    if not badge:
        return

    location = update.location_note or update.project.location
    lines = [
        f"{badge}",
        f"Project: [{update.project.code}] {update.project.title}",
        f"Location: {location}",
        f"By: {update.author.display_name}",
        "",
        update.description,
    ]
    send_telegram_async(group_id, "\n".join(lines))


def notify_comment_created(comment) -> None:
    """
    Triggered on new UpdateComment.
    Notifies mentioned users (with telegram_chat_id) and update author (if different).
    """
    if not is_telegram_configured():
        return

    recipients: set[str] = set()
    update = comment.update

    if update.author_id != comment.author_id and update.author.telegram_chat_id:
        recipients.add(update.author.telegram_chat_id)

    for user in comment.mentioned_users.all():
        if user.pk != comment.author_id and user.telegram_chat_id:
            recipients.add(user.telegram_chat_id)

    if not recipients:
        return

    text = (
        f"💬 New Comment on [{update.project.code}] {update.project.title}\n"
        f"From: {comment.author.display_name}\n\n"
        f"{comment.body}"
    )
    send_telegram_async(recipients, text)


def _split_message(text: str, max_len: int = 4000) -> list[str]:
    if len(text) <= max_len:
        return [text]
    chunks: list[str] = []
    remaining = text
    while len(remaining) > max_len:
        split_at = remaining.rfind("\n", 0, max_len)
        if split_at == -1:
            split_at = max_len
        chunks.append(remaining[:split_at].strip())
        remaining = remaining[split_at:].strip()
    if remaining:
        chunks.append(remaining)
    return chunks
