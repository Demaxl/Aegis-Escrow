import pytest
from django.db import IntegrityError, transaction

from users.models import User

pytestmark = pytest.mark.django_db

LOWER = '0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266'
CHECKSUM = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266'


def test_wallet_address_is_checksummed_on_create():
    user = User.objects.create_user(wallet_address=LOWER)
    assert user.wallet_address == CHECKSUM


def test_wallet_address_checksummed_on_direct_save():
    user = User(wallet_address=LOWER)
    user.save()
    user.refresh_from_db()
    assert user.wallet_address == CHECKSUM


def test_duplicate_address_rejected_regardless_of_case():
    User.objects.create_user(wallet_address=CHECKSUM)
    with pytest.raises(IntegrityError), transaction.atomic():
        User.objects.create_user(wallet_address=LOWER)


def test_invalid_address_rejected():
    with pytest.raises(ValueError):
        User.objects.create_user(wallet_address='not-an-address')


def test_password_is_unusable_by_default():
    user = User.objects.create_user(wallet_address=LOWER)
    assert not user.has_usable_password()


def test_default_role_is_user():
    user = User.objects.create_user(wallet_address=LOWER)
    assert user.role == User.Role.USER
