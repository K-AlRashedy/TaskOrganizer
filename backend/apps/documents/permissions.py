from apps.accounts.models import User


def can_upload_document(user: User) -> bool:
    if not user or not user.is_authenticated:
        return False
    return bool(
        user.is_admin_role
        or user.role in {User.Role.ENGINEER, User.Role.MANAGER}
    )


def can_review_document(user: User) -> bool:
    """Only Department Manager and Admin can approve or reject versions."""
    if not user or not user.is_authenticated:
        return False
    return bool(user.is_admin_role or user.role == User.Role.MANAGER)


def can_create_change_request(user: User) -> bool:
    if not user or not user.is_authenticated:
        return False
    return bool(
        user.is_admin_role
        or user.role in {User.Role.MANAGER, User.Role.ENGINEER}
    )


def can_resolve_change_request(user: User) -> bool:
    if not user or not user.is_authenticated:
        return False
    return bool(
        user.is_admin_role
        or user.role in {User.Role.ENGINEER, User.Role.MANAGER}
    )


def can_verify_or_reopen_change_request(user: User) -> bool:
    return can_review_document(user)


def can_delete_document(user: User) -> bool:
    return bool(user and user.is_authenticated and user.is_admin_role)
