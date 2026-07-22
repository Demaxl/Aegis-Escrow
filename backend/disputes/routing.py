from django.urls import re_path

from .consumers import DisputeChatConsumer

websocket_urlpatterns = [
    re_path(r'ws/disputes/(?P<dispute_id>\d+)/$', DisputeChatConsumer.as_asgi()),
]
