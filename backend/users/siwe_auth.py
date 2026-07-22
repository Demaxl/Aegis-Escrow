"""Core Sign-In With Ethereum (EIP-4361) helpers.

Keeps the nonce lifecycle and signature verification logic out of the views so it
can be unit tested in isolation.
"""
import secrets
import string
from datetime import timedelta

from django.conf import settings
from django.utils import timezone
from siwe import SiweMessage, VerificationError

from .managers import normalize_wallet_address
from .models import SiweNonce, User
from .permissions import promote_configured_admin

_NONCE_ALPHABET = string.ascii_letters + string.digits


class SiweAuthError(Exception):
    """Raised when a SIWE nonce request or verification fails validation."""


def generate_nonce(length: int = 24) -> str:
    """Return an EIP-4361 compliant alphanumeric nonce."""
    return ''.join(secrets.choice(_NONCE_ALPHABET) for _ in range(length))


def create_nonce(wallet_address: str) -> SiweNonce:
    """Issue and persist a fresh single-use nonce for ``wallet_address``."""
    try:
        address = normalize_wallet_address(wallet_address)
    except ValueError as exc:
        raise SiweAuthError(str(exc)) from exc

    expires_at = timezone.now() + timedelta(seconds=settings.SIWE_NONCE_TTL_SECONDS)
    return SiweNonce.objects.create(
        wallet_address=address,
        nonce=generate_nonce(),
        expires_at=expires_at,
    )


def verify_message(message: str, signature: str) -> User:
    """Verify a signed SIWE message and return the authenticated user.

    Consumes the matching nonce and upserts the ``User`` row. Raises
    ``SiweAuthError`` for any validation failure.
    """
    try:
        siwe_message = SiweMessage.from_message(message)
    except Exception as exc:  # noqa: BLE001 - siwe raises assorted parse errors
        raise SiweAuthError('Malformed SIWE message.') from exc

    address = normalize_wallet_address(siwe_message.address)

    if siwe_message.domain != settings.SIWE_DOMAIN:
        raise SiweAuthError('SIWE domain mismatch.')
    if int(siwe_message.chain_id) != int(settings.SIWE_CHAIN_ID):
        raise SiweAuthError('SIWE chain id mismatch.')

    try:
        nonce_record = SiweNonce.objects.get(nonce=siwe_message.nonce, wallet_address=address)
    except SiweNonce.DoesNotExist as exc:
        raise SiweAuthError('Unknown or already-used nonce.') from exc

    if not nonce_record.is_valid():
        raise SiweAuthError('Nonce has expired or already been used.')

    try:
        siwe_message.verify(signature, domain=settings.SIWE_DOMAIN, nonce=nonce_record.nonce)
    except VerificationError as exc:
        raise SiweAuthError('Signature verification failed.') from exc

    nonce_record.consumed_at = timezone.now()
    nonce_record.save(update_fields=['consumed_at'])

    user, _ = User.objects.get_or_create(wallet_address=address)
    promote_configured_admin(user)
    return user
