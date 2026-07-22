from django.conf import settings
from django.db import models

from users.managers import normalize_wallet_address


class Dispute(models.Model):
    """Off-chain dispute record linked to an on-chain escrow id."""

    class Status(models.TextChoices):
        OPEN = 'open', 'Open'
        ASSIGNED = 'assigned', 'Assigned'
        RESOLVED = 'resolved', 'Resolved'
        CLOSED = 'closed', 'Closed'

    class Resolution(models.IntegerChoices):
        REFUND_BUYER = 0, 'Refund buyer'
        PAY_SELLER = 1, 'Pay seller'
        SPLIT = 2, 'Split'

    escrow_id = models.PositiveBigIntegerField(unique=True)
    buyer_address = models.CharField(max_length=42)
    seller_address = models.CharField(max_length=42)
    raised_by = models.CharField(max_length=42)
    assigned_arbitrator = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
        related_name='assigned_disputes',
    )
    status = models.CharField(max_length=16, choices=Status.choices, default=Status.OPEN)
    resolution = models.PositiveSmallIntegerField(
        choices=Resolution.choices,
        null=True,
        blank=True,
    )
    split_bps = models.PositiveIntegerField(null=True, blank=True)
    tx_hash = models.CharField(max_length=66, blank=True, default='')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']
        indexes = [
            models.Index(fields=['escrow_id']),
            models.Index(fields=['status']),
            models.Index(fields=['assigned_arbitrator']),
        ]

    def __str__(self) -> str:
        return f'Dispute #{self.pk} (escrow {self.escrow_id})'

    def save(self, *args, **kwargs):
        self.buyer_address = normalize_wallet_address(self.buyer_address)
        self.seller_address = normalize_wallet_address(self.seller_address)
        self.raised_by = normalize_wallet_address(self.raised_by)
        super().save(*args, **kwargs)

    def is_participant_wallet(self, wallet_address: str) -> bool:
        try:
            wallet = normalize_wallet_address(wallet_address)
        except ValueError:
            return False
        return wallet in {self.buyer_address, self.seller_address}

    def can_access(self, user) -> bool:
        if not user or not user.is_authenticated:
            return False
        if user.role == user.Role.ADMIN:
            return True
        if self.is_participant_wallet(user.wallet_address):
            return True
        if self.assigned_arbitrator_id and self.assigned_arbitrator_id == user.id:
            return True
        if user.role in {user.Role.ARBITRATOR, user.Role.ADMIN} and self.status == self.Status.OPEN:
            return True
        return False


class Message(models.Model):
    """Chat message within a dispute thread."""

    MAX_BODY_LENGTH = 4000

    dispute = models.ForeignKey(Dispute, on_delete=models.CASCADE, related_name='messages')
    sender_wallet = models.CharField(max_length=42)
    body = models.TextField(max_length=MAX_BODY_LENGTH)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['created_at']
        indexes = [
            models.Index(fields=['dispute', 'created_at']),
        ]

    def __str__(self) -> str:
        return f'Message #{self.pk} on dispute {self.dispute_id}'

    def save(self, *args, **kwargs):
        self.sender_wallet = normalize_wallet_address(self.sender_wallet)
        super().save(*args, **kwargs)
