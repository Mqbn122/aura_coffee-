import json
from channels.generic.websocket import AsyncWebsocketConsumer


class AuraRealtimeConsumer(AsyncWebsocketConsumer):
    async def connect(self):
        await self.channel_layer.group_add('aura_updates', self.channel_name)
        await self.accept()

    async def disconnect(self, close_code):
        await self.channel_layer.group_discard('aura_updates', self.channel_name)

    async def aura_event(self, event):
        await self.send(text_data=json.dumps(event['payload']))
