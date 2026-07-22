import os

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'aegis.settings')

from django.core.asgi import get_asgi_application

django_asgi_app = get_asgi_application()

from channels.routing import ProtocolTypeRouter, URLRouter

from disputes.middleware import JwtAuthMiddleware
from disputes.routing import websocket_urlpatterns

application = ProtocolTypeRouter({
    'http': django_asgi_app,
    'websocket': JwtAuthMiddleware(URLRouter(websocket_urlpatterns)),
})
