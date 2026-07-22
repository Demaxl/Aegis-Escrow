from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer

from .models import Dispute, Message
from .serializers import DisputeSerializer, MessageSerializer


def dispute_group_name(dispute_id: int) -> str:
    return f'dispute_{dispute_id}'


def broadcast_dispute_event(dispute: Dispute, event_type: str) -> None:
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    payload = {
        'type': 'dispute.event',
        'event': event_type,
        'dispute': DisputeSerializer(dispute).data,
    }
    async_to_sync(channel_layer.group_send)(dispute_group_name(dispute.id), payload)


def broadcast_chat_message(message: Message) -> None:
    channel_layer = get_channel_layer()
    if channel_layer is None:
        return
    payload = {
        'type': 'chat.message',
        'message': MessageSerializer(message).data,
    }
    async_to_sync(channel_layer.group_send)(dispute_group_name(message.dispute_id), payload)
