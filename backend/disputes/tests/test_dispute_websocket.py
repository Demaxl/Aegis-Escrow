import pytest
from channels.testing import WebsocketCommunicator
from eth_account import Account

from aegis.asgi import application
from disputes.models import Dispute, Message
from users.models import User

from .conftest import auth_token

pytestmark = [pytest.mark.django_db(transaction=True)]


@pytest.fixture
def open_dispute(buyer_account, seller_account):
    return Dispute.objects.create(
        escrow_id=100,
        buyer_address=buyer_account.address,
        seller_address=seller_account.address,
        raised_by=buyer_account.address,
    )


@pytest.fixture
def buyer_token(buyer_account):
    return auth_token(buyer_account.address)


@pytest.fixture
def arbitrator_token(arbitrator_account):
    return auth_token(arbitrator_account.address, role=User.Role.ARBITRATOR)


@pytest.fixture
def stranger_token():
    stranger = Account.create()
    return auth_token(stranger.address)


@pytest.mark.asyncio
async def test_websocket_requires_auth(open_dispute):
    communicator = WebsocketCommunicator(application, f'/ws/disputes/{open_dispute.id}/')
    connected, _ = await communicator.connect()
    assert connected is False
    await communicator.disconnect()


@pytest.mark.asyncio
async def test_participant_can_send_and_receive_message(open_dispute, buyer_token):
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token={buyer_token}',
    )
    connected, _ = await communicator.connect()
    assert connected is True

    await communicator.send_json_to({'body': 'Need help with delivery'})
    response = await communicator.receive_json_from()
    assert response['type'] == 'chat.message'
    assert response['message']['body'] == 'Need help with delivery'
    assert Message.objects.filter(dispute_id=open_dispute.id).count() == 1
    await communicator.disconnect()


@pytest.mark.asyncio
async def test_stranger_rejected(open_dispute, stranger_token):
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token={stranger_token}',
    )
    connected, _ = await communicator.connect()
    assert connected is False


@pytest.mark.asyncio
async def test_arbitrator_can_connect_to_open_dispute(open_dispute, arbitrator_token):
    communicator = WebsocketCommunicator(
        application,
        f'/ws/disputes/{open_dispute.id}/?token={arbitrator_token}',
    )
    connected, _ = await communicator.connect()
    assert connected is True
    await communicator.disconnect()
