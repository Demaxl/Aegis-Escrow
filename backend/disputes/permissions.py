from rest_framework.permissions import BasePermission

from users.models import User
from users.permissions import IsAdmin  # noqa: F401 — re-exported for existing imports


class IsArbitrator(BasePermission):
    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.role in {User.Role.ARBITRATOR, User.Role.ADMIN}
        )


class IsDisputeParticipant(BasePermission):
    """Allow access when the user can view or participate in the dispute."""

    def has_object_permission(self, request, view, obj):
        return obj.can_access(request.user)
