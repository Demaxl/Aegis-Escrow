from django.contrib.auth.models import AbstractBaseUser, PermissionsMixin
from django.db import models
from django.utils import timezone

from .managers import UserManager, normalize_wallet_address


class User(AbstractBaseUser, PermissionsMixin):
    """A user identified by their Ethereum wallet address.

    Authentication happens via wallet signatures (SIWE); passwords are unused.
    """

    class Role(models.TextChoices):
        USER = 'user', 'User'
        ARBITRATOR = 'arbitrator', 'Arbitrator'
        ADMIN = 'admin', 'Admin'

    wallet_address = models.CharField(max_length=42, unique=True)
    role = models.CharField(max_length=16, choices=Role.choices, default=Role.USER)

    is_active = models.BooleanField(default=True)
    is_staff = models.BooleanField(default=False)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    objects = UserManager()

    USERNAME_FIELD = 'wallet_address'
    REQUIRED_FIELDS = []

    class Meta:
        ordering = ['-created_at']

    def __str__(self) -> str:
        return self.wallet_address

    def save(self, *args, **kwargs):
        if self.wallet_address:
            self.wallet_address = normalize_wallet_address(self.wallet_address)
        super().save(*args, **kwargs)


class SiweNonce(models.Model):
    """A single-use nonce issued for a wallet to sign during SIWE login."""

    wallet_address = models.CharField(max_length=42, db_index=True)
    nonce = models.CharField(max_length=64, unique=True)
    issued_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField()
    consumed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-issued_at']

    def __str__(self) -> str:
        return f'{self.wallet_address}:{self.nonce}'

    @property
    def is_consumed(self) -> bool:
        return self.consumed_at is not None

    def is_expired(self, at=None) -> bool:
        return (at or timezone.now()) >= self.expires_at

    def is_valid(self, at=None) -> bool:
        return not self.is_consumed and not self.is_expired(at)
