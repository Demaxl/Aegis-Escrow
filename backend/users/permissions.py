from django.conf import settings
from rest_framework.permissions import BasePermission

from .managers import normalize_wallet_address
from .models import User


def configured_admin_wallets() -> set[str]:
    """Checksummed wallet addresses treated as platform admins."""
    wallets: set[str] = set()
    for raw in getattr(settings, 'ADMIN_WALLET_ADDRESSES', []) or []:
        try:
            wallets.add(normalize_wallet_address(raw))
        except ValueError:
            continue
    return wallets


def promote_configured_admin(user: User) -> bool:
    """If ``user`` is in ADMIN_WALLET_ADDRESSES, ensure role is ADMIN. Returns True if admin."""
    if user.wallet_address in configured_admin_wallets():
        if user.role != User.Role.ADMIN:
            user.role = User.Role.ADMIN
            user.save(update_fields=['role', 'updated_at'])
        return True
    return user.role == User.Role.ADMIN


class IsAdmin(BasePermission):
    """Allow backend admins and wallets listed in ADMIN_WALLET_ADDRESSES."""

    def has_permission(self, request, view):
        user = request.user
        if not user or not user.is_authenticated:
            return False
        return promote_configured_admin(user)
