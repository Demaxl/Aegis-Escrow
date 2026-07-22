import pytest
from django.urls import reverse

from disputes.models import Dispute, Message

from .conftest import dispute_payload

pytestmark = pytest.mark.django_db


def test_create_dispute_as_buyer(buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    response = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    assert response.status_code == 201
    assert response.data['escrow_id'] == 1
    assert response.data['status'] == Dispute.Status.OPEN
    assert Dispute.objects.count() == 1


def test_create_dispute_is_idempotent(buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    first = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    second = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    assert first.status_code == 201
    assert second.status_code == 200
    assert Dispute.objects.count() == 1


def test_stranger_cannot_create_dispute(stranger_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    response = stranger_api.post(reverse('dispute-list-create'), payload, format='json')
    assert response.status_code == 403


def test_list_disputes_by_escrow_id(buyer_api, seller_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address, escrow_id=42)
    buyer_api.post(reverse('dispute-list-create'), payload, format='json')

    buyer_list = buyer_api.get(reverse('dispute-list-create'), {'escrow_id': 42})
    assert buyer_list.status_code == 200
    assert len(buyer_list.data) == 1

    seller_list = seller_api.get(reverse('dispute-list-create'), {'escrow_id': 42})
    assert seller_list.status_code == 200
    assert len(seller_list.data) == 1


def test_arbitrator_sees_open_dispute_in_pool(arbitrator_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    buyer_api.post(reverse('dispute-list-create'), payload, format='json')

    response = arbitrator_api.get(reverse('arbitrator-disputes'))
    assert response.status_code == 200
    assert len(response.data) == 1


def test_arbitrator_can_claim_open_dispute(arbitrator_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']

    claim = arbitrator_api.post(reverse('dispute-claim', kwargs={'pk': dispute_id}))
    assert claim.status_code == 200
    assert claim.data['status'] == Dispute.Status.ASSIGNED
    assert claim.data['assigned_arbitrator']['wallet_address']


def test_admin_can_assign_arbitrator(admin_api, arbitrator_api, buyer_api, buyer_account, seller_account, arbitrator_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']

    assign = admin_api.post(
        reverse('dispute-assign', kwargs={'pk': dispute_id}),
        {'arbitrator_wallet': arbitrator_account.address},
        format='json',
    )
    assert assign.status_code == 200
    assert assign.data['assigned_arbitrator']['wallet_address'] == arbitrator_account.address


def test_arbitrator_can_patch_resolution(arbitrator_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']
    arbitrator_api.post(reverse('dispute-claim', kwargs={'pk': dispute_id}))

    patch = arbitrator_api.patch(
        reverse('dispute-detail', kwargs={'pk': dispute_id}),
        {'status': Dispute.Status.RESOLVED, 'resolution': Dispute.Resolution.REFUND_BUYER},
        format='json',
    )
    assert patch.status_code == 200
    assert patch.data['status'] == Dispute.Status.RESOLVED
    assert patch.data['resolution'] == Dispute.Resolution.REFUND_BUYER


def test_participant_cannot_patch_resolution(buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']

    patch = buyer_api.patch(
        reverse('dispute-detail', kwargs={'pk': dispute_id}),
        {'status': Dispute.Status.RESOLVED, 'resolution': Dispute.Resolution.REFUND_BUYER},
        format='json',
    )
    assert patch.status_code == 403


def test_stranger_cannot_view_dispute(stranger_api, buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']

    response = stranger_api.get(reverse('dispute-detail', kwargs={'pk': dispute_id}))
    assert response.status_code == 403


def test_message_history_empty_then_accessible(buyer_api, buyer_account, seller_account):
    payload = dispute_payload(buyer_account.address, seller_account.address)
    created = buyer_api.post(reverse('dispute-list-create'), payload, format='json')
    dispute_id = created.data['id']

    response = buyer_api.get(reverse('dispute-messages', kwargs={'pk': dispute_id}))
    assert response.status_code == 200
    assert response.data['results'] == []

    Message.objects.create(dispute_id=dispute_id, sender_wallet=buyer_account.address, body='hello')
    response = buyer_api.get(reverse('dispute-messages', kwargs={'pk': dispute_id}))
    assert response.status_code == 200
    assert len(response.data['results']) == 1
    assert response.data['results'][0]['body'] == 'hello'
