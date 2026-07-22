import os

import pytest
from eth_account import Account
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import RefreshToken

from users.models import User


@pytest.fixture(autouse=True)
def use_in_memory_channel_layer(settings):
    settings.CHANNEL_LAYERS = {
        'default': {
            'BACKEND': 'channels.layers.InMemoryChannelLayer',
        },
    }


@pytest.fixture(autouse=True)
def allow_async_unsafe():
    old = os.environ.get('DJANGO_ALLOW_ASYNC_UNSAFE')
    os.environ['DJANGO_ALLOW_ASYNC_UNSAFE'] = 'true'
    yield
    if old is None:
        os.environ.pop('DJANGO_ALLOW_ASYNC_UNSAFE', None)
    else:
        os.environ['DJANGO_ALLOW_ASYNC_UNSAFE'] = old


@pytest.fixture
def api():
    return APIClient()


@pytest.fixture
def buyer_account():
    return Account.create()


@pytest.fixture
def seller_account():
    return Account.create()


@pytest.fixture
def arbitrator_account():
    return Account.create()


@pytest.fixture
def stranger_account():
    return Account.create()


def _auth_client(api: APIClient, wallet_address: str, role=User.Role.USER) -> APIClient:
    user, _ = User.objects.get_or_create(
        wallet_address=wallet_address,
        defaults={'role': role},
    )
    if user.role != role:
        user.role = role
        user.save(update_fields=['role'])
    token = str(RefreshToken.for_user(user).access_token)
    api.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')
    return api


@pytest.fixture
def buyer_api(buyer_account):
    return _auth_client(APIClient(), buyer_account.address)


@pytest.fixture
def seller_api(seller_account):
    return _auth_client(APIClient(), seller_account.address)


@pytest.fixture
def arbitrator_api(arbitrator_account):
    return _auth_client(APIClient(), arbitrator_account.address, role=User.Role.ARBITRATOR)


@pytest.fixture
def admin_api():
    admin = Account.create()
    return _auth_client(APIClient(), admin.address, role=User.Role.ADMIN)


@pytest.fixture
def stranger_api(stranger_account):
    return _auth_client(APIClient(), stranger_account.address)


def auth_token(wallet_address: str, role=User.Role.USER) -> str:
    user, _ = User.objects.get_or_create(
        wallet_address=wallet_address,
        defaults={'role': role},
    )
    if user.role != role:
        user.role = role
        user.save(update_fields=['role'])
    return str(RefreshToken.for_user(user).access_token)


def dispute_payload(buyer_address: str, seller_address: str, *, escrow_id=1, raised_by=None, tx_hash='0xabc'):
    return {
        'escrow_id': escrow_id,
        'buyer_address': buyer_address,
        'seller_address': seller_address,
        'raised_by': raised_by or buyer_address,
        'tx_hash': tx_hash,
    }
