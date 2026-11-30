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
    - TECHNICIAN: Read all tasks on visible projects; PATCH/PUT status of tasks assigned to them or unassigned.
    - MANAGER: Read-only (or assign/edit? Manager follows up on projects & updates).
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
            is_assigned = obj.assigned_to.filter(pk=request.user.pk).exists()
            is_unassigned = not obj.assigned_to.exists()
            if not (is_assigned or is_unassigned):
                return False
            allowed_fields = {"status"}
            incoming_fields = set(request.data.keys())
            return incoming_fields.issubset(allowed_fields) and len(incoming_fields) > 0
        return False


class UpdateAndPhotoPermission(permissions.BasePermission):
    """
    RBAC for Project Updates & Photos:
    - ADMIN (Super Admin): Read, Create, Edit, and ONLY role allowed to Delete updates.
    - ENGINEER & MANAGER: Read, Create, Edit text (cannot delete updates).
    - TECHNICIAN: Read & Create (cannot edit or delete).
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role:
            return True
        if request.method == "DELETE":
            return False
        if request.user.role in {User.Role.ENGINEER, User.Role.MANAGER}:
            return request.method in {"POST", "PUT", "PATCH"}
        if request.user.role == User.Role.TECHNICIAN:
            return request.method == "POST"
        return False

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        if request.user.is_admin_role:
            return True
        if request.method == "DELETE":
            return False
        if request.user.role in {User.Role.ENGINEER, User.Role.MANAGER}:
            return request.method in {"POST", "PUT", "PATCH"}
        if request.user.role == User.Role.TECHNICIAN and request.method == "POST":
            return True
        return False


class SideTaskPermission(permissions.BasePermission):
    """
    RBAC for Standalone Side Tasks:
    - All authenticated users can read and create side tasks.
    - ADMIN, ENGINEER, MANAGER can edit all fields.
    - TECHNICIAN can update status / what_happened on assigned or unassigned side tasks.
    - Only ADMIN can delete side tasks.
    """

    def has_permission(self, request, view):
        if not _is_authenticated(request):
            return False
        if request.method in permissions.SAFE_METHODS or request.method == "POST":
            return True
        if request.user.is_admin_role:
            return True
        if request.method == "DELETE":
            return False
        return request.method in {"PUT", "PATCH"}

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS or request.method == "POST":
            return True
        if request.user.is_admin_role:
            return True
        if request.method == "DELETE":
            return False
        if request.user.role in {User.Role.ENGINEER, User.Role.MANAGER}:
            return True
        if request.user.role == User.Role.TECHNICIAN:
            is_assigned = obj.assigned_to.filter(pk=request.user.pk).exists()
            is_unassigned = not obj.assigned_to.exists()
            is_creator = obj.created_by_id == request.user.pk
            return is_assigned or is_unassigned or is_creator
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
