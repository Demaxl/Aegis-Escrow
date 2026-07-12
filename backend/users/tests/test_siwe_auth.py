from datetime import datetime, timezone

import pytest
from django.conf import settings
from django.urls import reverse
from eth_account import Account
from eth_account.messages import encode_defunct
from rest_framework.test import APIClient
from siwe import SiweMessage

from users.models import SiweNonce, User

pytestmark = pytest.mark.django_db


def _build_signed_message(account, nonce, *, address=None, chain_id=None, domain=None):
    message = SiweMessage(
        domain=domain or settings.SIWE_DOMAIN,
        address=address or account.address,
        statement=settings.SIWE_STATEMENT,
        uri=settings.SIWE_URI,
        version='1',
        chain_id=chain_id or settings.SIWE_CHAIN_ID,
        nonce=nonce,
        issued_at=datetime.now(timezone.utc).isoformat(),
    )
    prepared = message.prepare_message()
    signed = Account.sign_message(encode_defunct(text=prepared), account.key)
    signature = signed.signature.hex()
    if not signature.startswith('0x'):
        signature = '0x' + signature
    return prepared, signature


@pytest.fixture
def api():
    return APIClient()


@pytest.fixture
def account():
    return Account.create()


def _request_nonce(api, address):
    response = api.post(reverse('auth-nonce'), {'wallet_address': address}, format='json')
    assert response.status_code == 200, response.data
    return response.data['nonce']


def test_nonce_endpoint_returns_siwe_fields(api, account):
    response = api.post(reverse('auth-nonce'), {'wallet_address': account.address}, format='json')
    assert response.status_code == 200
    body = response.data
    assert body['nonce']
    assert body['domain'] == settings.SIWE_DOMAIN
    assert body['chain_id'] == settings.SIWE_CHAIN_ID
    assert SiweNonce.objects.filter(nonce=body['nonce']).exists()


def test_invalid_address_nonce_request_rejected(api):
    response = api.post(reverse('auth-nonce'), {'wallet_address': '0xabc'}, format='json')
    assert response.status_code == 400


def test_full_login_flow_issues_jwt_and_creates_user(api, account):
    nonce = _request_nonce(api, account.address)
    message, signature = _build_signed_message(account, nonce)

    response = api.post(reverse('auth-verify'), {'message': message, 'signature': signature}, format='json')
    assert response.status_code == 200, response.data
    assert response.data['access']
    assert response.data['refresh']
    assert response.data['user']['wallet_address'] == account.address
    assert User.objects.filter(wallet_address=account.address).exists()

    access = response.data['access']
    me = api.get(reverse('auth-me'), HTTP_AUTHORIZATION=f'Bearer {access}')
    assert me.status_code == 200
    assert me.data['wallet_address'] == account.address


def test_nonce_cannot_be_replayed(api, account):
    nonce = _request_nonce(api, account.address)
    message, signature = _build_signed_message(account, nonce)

    first = api.post(reverse('auth-verify'), {'message': message, 'signature': signature}, format='json')
    assert first.status_code == 200

    replay = api.post(reverse('auth-verify'), {'message': message, 'signature': signature}, format='json')
    assert replay.status_code == 400


def test_expired_nonce_rejected(api, account):
    nonce = _request_nonce(api, account.address)
    record = SiweNonce.objects.get(nonce=nonce)
    record.expires_at = datetime.now(timezone.utc).replace(year=2000)
    record.save(update_fields=['expires_at'])

    message, signature = _build_signed_message(account, nonce)
    response = api.post(reverse('auth-verify'), {'message': message, 'signature': signature}, format='json')
    assert response.status_code == 400


def test_signature_from_wrong_key_rejected(api, account):
    other = Account.create()
    nonce = _request_nonce(api, account.address)
    # Message claims `account` but is signed by `other`.
    message = SiweMessage(
        domain=settings.SIWE_DOMAIN,
        address=account.address,
        statement=settings.SIWE_STATEMENT,
        uri=settings.SIWE_URI,
        version='1',
        chain_id=settings.SIWE_CHAIN_ID,
        nonce=nonce,
        issued_at=datetime.now(timezone.utc).isoformat(),
    ).prepare_message()
    signed = Account.sign_message(encode_defunct(text=message), other.key)
    signature = signed.signature.hex()
    if not signature.startswith('0x'):
        signature = '0x' + signature

    response = api.post(reverse('auth-verify'), {'message': message, 'signature': signature}, format='json')
    assert response.status_code == 400


def test_me_requires_authentication(api):
    response = api.get(reverse('auth-me'))
    assert response.status_code == 401
