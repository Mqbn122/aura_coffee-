import os
from django.core.asgi import get_asgi_application
from channels.routing import ProtocolTypeRouter, URLRouter
from channels.auth import AuthMiddlewareStack
from django.urls import path
from apps.catalog.consumers import AuraRealtimeConsumer

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')

application = ProtocolTypeRouter({
    'http': get_asgi_application(),
    'websocket': AuthMiddlewareStack(
        URLRouter([
            path('ws/catalog/', AuraRealtimeConsumer.as_asgi()),
            path('ws/orders/', AuraRealtimeConsumer.as_asgi()),
        ])
    ),
})
