from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.db.models.signals import post_delete, post_save
from django.dispatch import receiver
from .models import Branch, CoffeeBean, Order, Product


def _broadcast(event_type: str, entity: str, obj_id: int):
    channel_layer = get_channel_layer()
    if channel_layer:
        async_to_sync(channel_layer.group_send)(
            'aura_updates',
            {
                'type': 'aura.event',
                'payload': {'type': event_type, 'entity': entity, 'id': obj_id},
            },
        )


@receiver([post_save, post_delete], sender=Product)
@receiver([post_save, post_delete], sender=CoffeeBean)
@receiver([post_save, post_delete], sender=Branch)
def on_catalog_changed(sender, instance, **kwargs):
    _broadcast('CATALOG_UPDATED', sender.__name__, instance.id)


@receiver(post_save, sender=Order)
def on_order_changed(sender, instance, **kwargs):
    _broadcast('ORDER_UPDATED', 'Order', instance.id)
