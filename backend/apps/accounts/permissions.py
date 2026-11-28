from rest_framework import permissions

from .models import User


def _is_authenticated(request) -> bool:
    return bool(request.user and request.user.is_authenticated)


class IsAdminRole(permissions.BasePermission):
    """Full administrative privileges."""

    def has_permission(self, request, view):
        return _is_authenticated(request) and request.user.is_admin_role


class IsAdminOrEngineer(permissions.BasePermission):
    """ADMIN or ENGINEER roles."""

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        return request.user.is_admin_role or request.user.role == User.Role.ENGINEER


class IsAdminEngineerOrManager(permissions.BasePermission):
    """ADMIN, ENGINEER, or MANAGER roles (e.g., reports & team summaries)."""

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        return request.user.is_admin_role or request.user.role in {
            User.Role.ENGINEER,
            User.Role.MANAGER,
        }


class ProjectPermission(permissions.BasePermission):
    """
    RBAC for Projects:
    - ADMIN: Full CRUD + hard delete.
    - ENGINEER: Read, Create, Edit; cannot hard-delete projects that have history.
    - TECHNICIAN: Read-only (filtered to open/assigned projects in queryset).
    - MANAGER: Read-only across all projects.
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role:
            return True
        if request.user.role == User.Role.ENGINEER:
            return request.method in {"POST", "PUT", "PATCH", "DELETE"}
        return False

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role:
            return True
        if request.user.role == User.Role.ENGINEER:
            if request.method == "DELETE":
                # Engineers cannot hard-delete projects with operational history
                has_history = (
                    obj.updates.exists()
                    or obj.tasks.exists()
                    or obj.attendance_assignments.exists()
                )
                return not has_history
            return True
        return False


class TaskPermission(permissions.BasePermission):
    """
    RBAC for Tasks:
    - ADMIN & ENGINEER: Full CRUD.
    - TECHNICIAN: Read all tasks on visible projects; PATCH/PUT only status of tasks assigned to them.
    - MANAGER: Read-only.
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role or request.user.role == User.Role.ENGINEER:
            return True
        if request.user.role == User.Role.TECHNICIAN:
            return request.method in {"PATCH", "PUT"}
        return False

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role or request.user.role == User.Role.ENGINEER:
            return True
        if request.user.role == User.Role.TECHNICIAN:
            if request.method not in {"PATCH", "PUT"}:
                return False
            # Technicians may only update tasks assigned to them (or open unassigned tasks on their project? Spec: assigned to them)
            is_assigned = obj.assigned_to.filter(pk=request.user.pk).exists()
            if not is_assigned:
                return False
            allowed_fields = {"status"}
            incoming_fields = set(request.data.keys())
            return incoming_fields.issubset(allowed_fields) and len(incoming_fields) > 0
        return False


class UpdateAndPhotoPermission(permissions.BasePermission):
    """
    RBAC for Project Updates & Photos:
    - ADMIN, ENGINEER, TECHNICIAN: Read & Create (ADMIN/ENGINEER may also edit/delete).
    - MANAGER: Read-only (cannot log field updates directly; communicates via comments).
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role or request.user.role == User.Role.ENGINEER:
            return True
        if request.user.role == User.Role.TECHNICIAN:
            return request.method == "POST"
        return False

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role or request.user.role == User.Role.ENGINEER:
            return True
        # Technicians can upload photos to updates on POST
        if request.user.role == User.Role.TECHNICIAN and request.method == "POST":
            return True
        return False


class CommentPermission(permissions.BasePermission):
    """
    RBAC for Update Comments:
    - All authenticated roles (ADMIN, ENGINEER, TECHNICIAN, MANAGER) can read & post comments.
    - Only ADMIN or comment author can edit/delete.
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS or request.method == "POST":
            return True
        return request.user.is_admin_role

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS or request.method == "POST":
            return True
        return request.user.is_admin_role or obj.author_id == request.user.pk


class AttendancePermission(permissions.BasePermission):
    """
    RBAC for Daily Attendance & Monthly Reports:
    - ADMIN & ENGINEER: Full read/write across team.
    - MANAGER: Read-only across team & monthly reports.
    - TECHNICIAN: Read-only own attendance history (enforced in queryset/views).
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        return request.user.is_admin_role or request.user.role == User.Role.ENGINEER
