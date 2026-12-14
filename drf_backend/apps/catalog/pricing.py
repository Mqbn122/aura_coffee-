"""Single source of truth for what a drink costs.

The app shows the options from `drink_options()` and orders are priced by
`unit_price()`, so the price a customer sees is the price they are charged.
"""
from rest_framework.exceptions import ValidationError

from .models import MilkOption

NO_MILK = 'Сүүгүй'
SYRUPS = {
    'Сиропгүй': 0,
    'Карамель сироп': 1200,
    'Ваниль сироп': 1200,
    'Самар сироп': 1200,
}
PACKAGING = {
    'Авч явах аяга (Таг + хүрээ)': 0,
    'Давхар ханатай термо аяга': 500,
    'Цаасан уут + тавиур': 1000,
}
EXTRA_SHOT_PRICE = 1500
MAX_EXTRA_SHOTS = 3


def milk_prices():
    """Milks managed in the admin, plus the always available "no milk"."""
    prices = dict(MilkOption.objects.order_by('pk').values_list('name', 'extra_price'))
    prices.setdefault(NO_MILK, 0)
    return prices


def drink_options():
    def rows(prices):
        return [{'name': name, 'extra_price': price} for name, price in prices.items()]

    return {
        'milks': rows(milk_prices()),
        'syrups': rows(SYRUPS),
        'packaging': rows(PACKAGING),
    }


def _extra(prices, name):
    if name in (None, ''):
        return 0
    if not isinstance(name, str) or name not in prices:
        # Never give an option away for free because its name is unknown.
        raise ValidationError({'error': f'"{name}" сонголт одоо боломжгүй байна. Сагснаасаа хасаад дахин сонгоно уу.'})
    return prices[name]


def unit_price(variant, options, milks):
    product = variant.product
    price = variant.price
    if product.product_type == 'bean':
        return price
    if not isinstance(options, dict):
        raise ValidationError({'error': 'Сонголтын мэдээлэл буруу байна.'})
    try:
        shots = int(options.get('extraShots') or 0)
    except (TypeError, ValueError):
        raise ValidationError({'error': 'Нэмэлт шотын тоо буруу байна.'})
    return (
        price
        + _extra(milks, options.get('milkName'))
        + _extra(SYRUPS, options.get('syrupName'))
        + _extra(PACKAGING, options.get('packagingName'))
        + min(MAX_EXTRA_SHOTS, max(0, shots)) * EXTRA_SHOT_PRICE
    )
