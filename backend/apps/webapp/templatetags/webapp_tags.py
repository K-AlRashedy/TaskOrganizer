from django import template
from django.utils.html import format_html

from apps.webapp.i18n import TONE_STYLES, VALUE_TONE_MAP, translate_enum

register = template.Library()


@register.simple_tag(takes_context=True)
def status_pill(context, group: str, code: str, extra_class: str = ""):
    lang = context.get("ui_lang", "ar")
    label = translate_enum(group, code, lang)
    tone = VALUE_TONE_MAP.get(code, "slate")
    pill_cls, dot_cls = TONE_STYLES.get(tone, TONE_STYLES["slate"])
    return format_html(
        '<span class="inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-medium {} {}">'
        '<span class="h-1.5 w-1.5 rounded-full shrink-0 {}"></span>'
        "{}"
        "</span>",
        pill_cls,
        extra_class,
        dot_cls,
        label,
    )


@register.simple_tag(takes_context=True)
def enum_label(context, group: str, code: str) -> str:
    lang = context.get("ui_lang", "ar")
    return translate_enum(group, code, lang)


@register.filter
def initials(user_or_name) -> str:
    if not user_or_name:
        return "U"
    name = (
        getattr(user_or_name, "display_name", None)
        or str(user_or_name)
    ).strip()
    if not name:
        return "U"
    parts = name.split()
    if len(parts) >= 2:
        return (parts[0][0] + parts[1][0]).upper()
    return name[:2].upper()


@register.filter
def dict_get(mapping, key):
    if isinstance(mapping, dict):
        return mapping.get(key)
    return None
