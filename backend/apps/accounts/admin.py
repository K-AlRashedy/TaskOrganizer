from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from unfold.admin import ModelAdmin
from unfold.forms import AdminPasswordChangeForm, UserChangeForm, UserCreationForm

from .models import User


@admin.register(User)
class UserAdmin(BaseUserAdmin, ModelAdmin):
    form = UserChangeForm
    add_form = UserCreationForm
    change_password_form = AdminPasswordChangeForm

    list_display = (
        "username",
        "first_name",
        "last_name",
        "role",
        "job_title",
        "preferred_language",
        "is_active_field_member",
        "is_active",
    )
    list_filter = ("role", "is_active_field_member", "preferred_language", "is_active")
    search_fields = ("username", "first_name", "last_name", "job_title", "phone", "email")
    ordering = ("role", "first_name", "username")

    fieldsets = BaseUserAdmin.fieldsets + (
        (
            "Industrial Team Profile",
            {
                "fields": (
                    "role",
                    "job_title",
                    "phone",
                    "telegram_chat_id",
                    "preferred_language",
                    "is_active_field_member",
                )
            },
        ),
    )

    add_fieldsets = BaseUserAdmin.add_fieldsets + (
        (
            "Industrial Team Profile",
            {
                "fields": (
                    "first_name",
                    "last_name",
                    "role",
                    "job_title",
                    "phone",
                    "telegram_chat_id",
                    "preferred_language",
                    "is_active_field_member",
                )
            },
        ),
    )
