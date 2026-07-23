import json

from channels.db import database_sync_to_async
from channels.generic.websocket import AsyncJsonWebsocketConsumer
from django.contrib.auth.models import AnonymousUser

from .models import Dispute, Message
from .serializers import MessageSerializer
from .services import dispute_group_name


class DisputeChatConsumer(AsyncJsonWebsocketConsumer):
    dispute_id: int
    dispute: Dispute | None = None
    group_name: str

    async def connect(self):
        user = self.scope.get('user')
        if not user or isinstance(user, AnonymousUser):
            await self.close(code=4401)
            return

        self.dispute_id = int(self.scope['url_route']['kwargs']['dispute_id'])
        self.group_name = dispute_group_name(self.dispute_id)

        self.dispute = await self._get_dispute(self.dispute_id)
        if self.dispute is None:
            await self.close(code=4404)
            return

        if not await self._can_access(user, self.dispute):
            await self.close(code=4403)
            return

        await self.channel_layer.group_add(self.group_name, self.channel_name)
        await self.accept()

    async def disconnect(self, close_code):
        if hasattr(self, 'group_name'):
            await self.channel_layer.group_discard(self.group_name, self.channel_name)

    async def receive_json(self, content, **kwargs):
        user = self.scope['user']
        dispute = await self._get_dispute(self.dispute_id)
        if dispute is None:
            await self.close(code=4404)
            return
        if not await self._can_access(user, dispute):
            await self.close(code=4403)
            return

        body = (content.get('body') or '').strip()
        if not body:
            await self.send_json({'error': 'Message body is required.'})
            return
        if len(body) > Message.MAX_BODY_LENGTH:
            await self.send_json({'error': f'Message exceeds {Message.MAX_BODY_LENGTH} characters.'})
            return

        message = await self._create_message(self.dispute_id, user.wallet_address, body)

        await self.channel_layer.group_send(
            self.group_name,
            {
                'type': 'chat.message',
                'message': MessageSerializer(message).data,
            },
        )

    async def chat_message(self, event):
        await self.send(text_data=json.dumps({
            'type': 'chat.message',
            'message': event['message'],
        }))

    async def dispute_event(self, event):
        await self.send(text_data=json.dumps({
            'type': event['event'],
            'dispute': event['dispute'],
        }))

    @database_sync_to_async
    def _get_dispute(self, dispute_id: int) -> Dispute | None:
        try:
            return Dispute.objects.select_related('assigned_arbitrator').get(pk=dispute_id)
        except Dispute.DoesNotExist:
            return None

    @database_sync_to_async
    def _can_access(self, user, dispute: Dispute) -> bool:
        return dispute.can_access(user)

    @database_sync_to_async
    def _create_message(self, dispute_id: int, sender_wallet: str, body: str) -> Message:
        message = Message.objects.create(
            dispute_id=dispute_id,
            sender_wallet=sender_wallet,
            body=body,
        )
        return message
