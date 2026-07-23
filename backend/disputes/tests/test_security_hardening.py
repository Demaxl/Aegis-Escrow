"""Phase 5 automated penetration-style security tests."""

import pytest
from channels.testing import WebsocketCommunicator
from django.urls import reverse
from eth_account import Account
from rest_framework.test import APIClient
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken

from aegis.asgi import application
from disputes.models import Dispute, Message
from users.models import User

from .conftest import auth_token, dispute_payload

pytestmark = pytest.mark.django_db


@pytest.fixture
def open_dispute(buyer_account, seller_account):
    return Dispute.objects.create(
        escrow_id=9001,
        buyer_address=buyer_account.address,
        seller_address=seller_account.address,
        raised_by=buyer_account.address,
    )


# --- Auth bypass ---


def test_unauthenticated_dispute_list_returns_401(api):
    response = api.get(reverse('dispute-list-create'))
    assert response.status_code == 401


def test_unauthenticated_dispute_create_returns_401(api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    response = api.post(reverse('dispute-list-create'), payload, format='json')
    assert response.status_code == 401


def test_unauthenticated_claim_returns_401(api, open_dispute):
    response = api.post(reverse('dispute-claim', kwargs={'pk': open_dispute.id}))
    assert response.status_code == 401


def test_unauthenticated_messages_returns_401(api, open_dispute):
    response = api.get(reverse('dispute-messages', kwargs={'pk': open_dispute.id}))
    assert response.status_code == 401


def test_forged_jwt_returns_401(api, open_dispute):
    api.credentials(HTTP_AUTHORIZATION='Bearer not.a.real.jwt')
    response = api.get(reverse('dispute-detail', kwargs={'pk': open_dispute.id}))
    assert response.status_code == 401


def test_expired_jwt_returns_401(api, buyer_account, open_dispute):
    from datetime import timedelta

    user, _ = User.objects.get_or_create(wallet_address=buyer_account.address)
    access = AccessToken.for_user(user)
    access.set_exp(lifetime=timedelta(seconds=-10))
    api.credentials(HTTP_AUTHORIZATION=f'Bearer {str(access)}')
    response = api.get(reverse('dispute-detail', kwargs={'pk': open_dispute.id}))
    assert response.status_code == 401


# --- IDOR ---


def test_stranger_cannot_list_other_disputes(stranger_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=77)
    buyer_api.post(reverse('dispute-list-create'), payload, format='json')

    response = stranger_api.get(reverse('dispute-list-create'))
    assert response.status_code == 200
    assert response.data == []


def test_stranger_cannot_read_messages(stranger_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=78)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']
    Message.objects.create(
        dispute_id=dispute_id,
        sender_wallet=buyer_account.address,
        body='secret evidence',
    )

    response = stranger_api.get(reverse('dispute-messages', kwargs={'pk': dispute_id}))
    assert response.status_code == 403


def test_buyer_of_a_cannot_read_dispute_b(buyer_api, seller_account, stranger_account):
    other_buyer = stranger_account
    Dispute.objects.create(
        escrow_id=88,
        buyer_address=other_buyer.address,
        seller_address=seller_account.address,
        raised_by=other_buyer.address,
    )
    other = Dispute.objects.get(escrow_id=88)
    response = buyer_api.get(reverse('dispute-detail', kwargs={'pk': other.id}))
    assert response.status_code == 403


# --- Privilege escalation ---


def test_user_cannot_claim_dispute(buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=91)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    response = buyer_api.post(reverse('dispute-claim', kwargs={'pk': created.data['id']}))
    assert response.status_code == 403


def test_user_cannot_assign_arbitrator(buyer_api, buyer_account, seller_account, arbitrator_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=92)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    User.objects.get_or_create(
        wallet_address=arbitrator_account.address,
        defaults={'role': User.Role.ARBITRATOR},
    )
    response = buyer_api.post(
        reverse('dispute-assign', kwargs={'pk': created.data['id']}),
        {'arbitrator_wallet': arbitrator_account.address},
        format='json',
    )
    assert response.status_code == 403


def test_user_cannot_list_arbitrator_pool(buyer_api):
    response = buyer_api.get(reverse('arbitrator-disputes'))
    assert response.status_code == 403


def test_user_cannot_upsert_admin_arbitrator(buyer_api, arbitrator_account):
    response = buyer_api.post(
        reverse('admin-arbitrator-upsert'),
        {'wallet_address': arbitrator_account.address},
        format='json',
    )
    assert response.status_code == 403


def test_demoted_arbitrator_cannot_claim(buyer_api, buyer_account, seller_account, arbitrator_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=93)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')

    user, _ = User.objects.get_or_create(
        wallet_address=arbitrator_account.address,
        defaults={'role': User.Role.ARBITRATOR},
    )
    user.role = User.Role.ARBITRATOR
    user.save(update_fields=['role'])
    token = str(RefreshToken.for_user(user).access_token)
    client = APIClient()
    client.credentials(HTTP_AUTHORIZATION=f'Bearer {token}')

    user.role = User.Role.USER
    user.save(update_fields=['role'])

    response = client.post(reverse('dispute-claim', kwargs={'pk': created.data['id']}))
    assert response.status_code == 403


# --- Rate limiting ---


def test_siwe_nonce_rate_limited(api, monkeypatch):
    from django.core.cache import cache

    from users.views import SiweRateThrottle

    cache.clear()
    # Class-level `rate` short-circuits get_rate() in SimpleRateThrottle.__init__.
    monkeypatch.setattr(SiweRateThrottle, 'rate', '2/min', raising=False)

    wallet = Account.create().address
    url = reverse('auth-nonce')
    assert api.post(url, {'wallet_address': wallet}, format='json').status_code == 200
    assert api.post(url, {'wallet_address': wallet}, format='json').status_code == 200
    limited = api.post(url, {'wallet_address': wallet}, format='json')
    assert limited.status_code == 429


# --- WebSocket ---


@pytest.mark.django_db(transaction=True)
@pytest.mark.asyncio
async def test_websocket_invalid_token_rejected(open_dispute):
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token=invalid.token.value',
    )
    connected, _ = await communicator.connect()
    assert connected is False


@pytest.mark.django_db(transaction=True)
@pytest.mark.asyncio
async def test_websocket_stranger_cannot_join(open_dispute):
    stranger = Account.create()
    token = auth_token(stranger.address)
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token={token}',
    )
    connected, _ = await communicator.connect()
    assert connected is False


@pytest.mark.django_db(transaction=True)
@pytest.mark.asyncio
async def test_websocket_authz_drift_rejects_after_access_revoked(open_dispute, buyer_account):
    """Participant connects, then is removed from the dispute; further sends must fail."""
    token = auth_token(buyer_account.address)
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token={token}',
    )
    connected, _ = await communicator.connect()
    assert connected is True

    open_dispute.buyer_address = Account.create().address
    open_dispute.seller_address = Account.create().address
    open_dispute.raised_by = open_dispute.buyer_address
    open_dispute.save()

    await communicator.send_json_to({'body': 'should be rejected'})
    event = await communicator.receive_output(timeout=2)
    assert event['type'] == 'websocket.close'
    assert event['code'] == 4403
    await communicator.disconnect()
