from django.core.management.base import BaseCommand
from django.contrib.auth.models import User
from apps.catalog.models import (
    Branch,
    Category,
    CoffeeBean,
    CustomerProfile,
    MilkOption,
    Product,
    ProductSize,
    ProductVariant,
    Promotion,
)


class Command(BaseCommand):
    help = 'AURA COFFEE бүтээгдэхүүн, салбар, кофены үр, хэрэглэгчийн анхны өгөгдөл (idempotent) үүсгэнэ'

    def handle(self, *args, **options):
        cat_names = [
            ('Espresso', 'espresso', 1),
            ('Americano', 'americano', 2),
            ('Cappuccino', 'cappuccino', 3),
            ('Latte', 'latte', 4),
            ('Flat White', 'flat-white', 5),
            ('Mocha', 'mocha', 6),
            ('Cold Brew', 'cold-brew', 7),
            ('Iced Coffee', 'iced-coffee', 8),
            ('Matcha & Signature', 'signature', 9),
            ('Кофены үр', 'coffee-beans', 10),
        ]
        cats = {}
        for name, slug, order in cat_names:
            c, _ = Category.objects.get_or_create(slug=slug, defaults={'name': name, 'sort_order': order})
            cats[slug] = c

        branch_data = [
            ('AURA Central', 'СБД, Амарын гудамж 14, Централ тауэр дэргэд', '7700-1101', '07:30', '22:30'),
            ('AURA Zaisan', 'ХУД, Зайсан 11-р хороо, Zaisan Hill', '7700-1102', '08:00', '23:00'),
            ('AURA Shangri-La', 'СБД, Олимпийн гудамж 19A, 1-р давхар', '7700-1103', '08:00', '22:00'),
            ('AURA River Garden', 'ХУД, Ривер Гарден хотхон, River Street', '7700-1104', '08:30', '22:00'),
            ('AURA Encanto', 'БЗД, Энканто таун, 2-р давхар', '7700-1105', '08:00', '21:30'),
            ('AURA Багшийн дээд', 'СБД, Бага тойруу, Багшийн дээдийн буудлын дэргэд', '7700-1106', '08:00', '21:00'),
            ('AURA Яармаг', 'ХУД, Яармаг, Наадамчдын зам', '7700-1107', '08:30', '21:30'),
        ]
        branches = []
        for name, addr, phone, o_t, c_t in branch_data:
            b, _ = Branch.objects.get_or_create(
                name=name,
                defaults={'address': addr, 'phone': phone, 'opening_time': o_t, 'closing_time': c_t},
            )
            branches.append(b)

        bean_data = [
            ('Ethiopia Yirgacheffe Kochere', 'Этиоп', 'Blue Bottle', 'light', 'Бергамот, мэлрэг цэцэг, тоор'),
            ('Ethiopia Guji Natural', 'Этиоп', 'Onyx Coffee Lab', 'light', 'Нэрс, гүзээлзгэнэ, зөгийн бал'),
            ('Colombia Supremo Huila', 'Колумб', 'AURA Roastery', 'medium', 'Карамель, сүүн шоколад, самар'),
            ('Colombia Pink Bourbon', 'Колумб', 'Intelligentsia', 'light', 'Ягаан бэрсүүт жүрж, карамель'),
            ('Brazil Santos Mogiana', 'Бразил', 'Stumptown', 'medium', 'Шарсан самар, хар шоколад'),
            ('Guatemala Antigua Volcan', 'Гватемал', 'Blue Bottle', 'medium', 'Какао, улаан алим, шанцай'),
            ('Kenya AA Nyeri', 'Кени', 'Onyx Coffee Lab', 'light', 'Үхрийн нүд, цитрус, дарсны амт'),
            ('Sumatra Mandheling', 'Индонез', 'AURA Roastery', 'dark', 'Хар какао, хуш мод, халуун ногоо'),
            ('Kyoto Espresso Blend', 'Бразил', '% Arabica', 'medium', 'Какао, ваниль, зөөлөн карамель'),
        ]
        beans = []
        for name, country, brand, roast, notes in bean_data:
            bn, _ = CoffeeBean.objects.get_or_create(
                name=name,
                defaults={'origin_country': country, 'brand': brand, 'roast_level': roast, 'flavor_notes': notes},
            )
            beans.append(bn)

        for label, ml, extra in [('Жижиг (250мл)', 250, 0), ('Дунд (350мл)', 350, 1200), ('Том (450мл)', 450, 2200)]:
            ProductSize.objects.get_or_create(name=label, defaults={'label_mn': label, 'volume_ml': ml, 'extra_price': extra})

        for milk, extra in [
            ('Энгийн сүү', 0),
            ('Овъёос сүү (Oat)', 2000),
            ('Бүйлс сүү (Almond)', 2000),
            ('Лактозгүй сүү', 1500),
        ]:
            MilkOption.objects.get_or_create(name=milk, defaults={'extra_price': extra})

        # (slug, bean, brand, country, name, price, type, roast, temp, featured, discount, rating, asset_image)
        sample_products = [
            ('espresso', beans[2], 'AURA Roastery', 'Колумб', 'Single Origin Espresso', 6500, 'drink', 'medium', 'hot', True, 0, 4.9, 'assets/images/product_espresso.jpg'),
            ('cappuccino', beans[2], 'AURA Roastery', 'Колумб', 'Cappuccino Velours', 8500, 'drink', 'medium', 'hot', True, 0, 4.9, 'assets/images/latte_art.jpg'),
            ('latte', beans[8], '% Arabica', 'Бразил', 'Kyoto Velvet Latte', 9500, 'drink', 'medium', 'both', True, 0, 4.9, 'assets/images/latte_art.jpg'),
            ('latte', beans[0], 'Blue Bottle', 'Этиоп', 'Salted Caramel Oat Latte', 10500, 'drink', 'medium', 'both', True, 10, 4.9, 'assets/images/latte_art.jpg'),
            ('americano', beans[4], 'Stumptown', 'Бразил', 'Classic House Americano', 7000, 'drink', 'medium', 'both', True, 0, 4.8, 'assets/images/product_americano.jpg'),
            ('flat-white', beans[8], '% Arabica', 'Бразил', 'Silky Flat White', 8900, 'drink', 'medium', 'hot', False, 0, 4.9, 'assets/images/latte_art.jpg'),
            ('mocha', beans[7], 'AURA Roastery', 'Индонез', 'Dark Belgian Mocha', 9800, 'drink', 'dark', 'both', False, 0, 4.8, 'assets/images/latte_art.jpg'),
            ('cold-brew', beans[1], 'Onyx Coffee Lab', 'Этиоп', '18h Kyoto Cold Brew', 8800, 'drink', 'light', 'iced', True, 0, 4.9, 'assets/images/cold_brew.jpg'),
            ('iced-coffee', beans[3], 'Intelligentsia', 'Колумб', 'Iced Spanish Vanilla Latte', 9600, 'drink', 'medium', 'iced', True, 0, 4.8, 'assets/images/cold_brew.jpg'),
            ('signature', beans[0], 'AURA Roastery', 'Этиоп', 'Ceremonial Uji Matcha Latte', 10200, 'drink', 'light', 'both', True, 0, 4.9, 'assets/images/matcha_signature.jpg'),
            ('coffee-beans', beans[0], 'Blue Bottle', 'Этиоп', 'Ethiopia Yirgacheffe Kochere (250г)', 42000, 'bean', 'light', 'both', True, 0, 4.9, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[1], 'Onyx Coffee Lab', 'Этиоп', 'Ethiopia Guji Natural (250г)', 46000, 'bean', 'light', 'both', True, 0, 5.0, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[2], 'AURA Roastery', 'Колумб', 'Colombia Supremo Huila (250г)', 36000, 'bean', 'medium', 'both', True, 0, 4.8, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[3], 'Intelligentsia', 'Колумб', 'Colombia Pink Bourbon (250г)', 44000, 'bean', 'light', 'both', False, 0, 4.9, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[4], 'Stumptown', 'Бразил', 'Brazil Santos Hair Bender (250г)', 34000, 'bean', 'medium', 'both', False, 0, 4.8, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[5], 'Blue Bottle', 'Гватемал', 'Guatemala Antigua Volcan (250г)', 41000, 'bean', 'medium', 'both', False, 0, 4.9, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[6], 'Onyx Coffee Lab', 'Кени', 'Kenya AA Nyeri Peaberry (250г)', 48000, 'bean', 'light', 'both', False, 0, 4.9, 'assets/images/beans_pack.jpg'),
            ('coffee-beans', beans[7], 'AURA Roastery', 'Индонез', 'Sumatra Mandheling Dark (250г)', 35000, 'bean', 'dark', 'both', False, 0, 4.7, 'assets/images/beans_pack.jpg'),
        ]

        for idx, (slug, bn, brand, country, name, price, ptype, roast, temp, featured, discount, rating, img) in enumerate(sample_products, start=1):
            prod, _ = Product.objects.update_or_create(
                name=name,
                defaults={
                    'category': cats[slug],
                    'coffee_bean': bn,
                    'brand': brand,
                    'origin_country': country,
                    'base_price': price,
                    'image_url': img,
                    'product_type': ptype,
                    'roast_level': roast,
                    'temperature_option': temp,
                    'flavor_notes': bn.flavor_notes,
                    'description': f'{brand} роастерийн {country} гаралтай шинэхэн хуурсан specialty сонголт. Амтны нот: {bn.flavor_notes}.',
                    'rating': rating,
                    'is_featured': featured,
                    'discount_percent': discount,
                },
            )
            variant_specs = (
                [('250г', price, '250G'), ('500г', int(price * 1.85), '500G')]
                if ptype == 'bean'
                else [
                    ('Жижиг (250мл)', price, 'S'),
                    ('Дунд (350мл)', price + 1200, 'M'),
                    ('Том (450мл)', price + 2200, 'L'),
                ]
            )
            for label, vprice, code in variant_specs:
                ProductVariant.objects.update_or_create(
                    sku=f'AURA-{idx:02d}-{code}',
                    defaults={'product': prod, 'size_or_weight': label, 'price': vprice, 'is_active': True},
                )

        Promotion.objects.update_or_create(
            promo_code='AURA10',
            defaults={
                'title': 'Өглөөний эспрессо урамшуулал',
                'description': 'Өглөө 08:00–11:00 цагийн хооронд AURA10 кодоор бүх захиалгадаа 10% хөнгөлөлт аваарай.',
                'discount_value': 10,
                'is_active': True,
            },
        )

        if not User.objects.filter(email='customer@auracoffee.mn').exists():
            u = User.objects.create_user('customer@auracoffee.mn', 'customer@auracoffee.mn', 'Aura2026!')
            CustomerProfile.objects.create(user=u, full_name='Тэмүүлэн', phone='9911-2233', loyalty_points=240)

        if not User.objects.filter(email='admin@auracoffee.mn').exists():
            User.objects.create_superuser('admin@auracoffee.mn', 'admin@auracoffee.mn', 'Admin2026!')

        self.stdout.write(self.style.SUCCESS('AURA COFFEE өгөгдөл (18 бүтээгдэхүүн, 5 салбар, 9 үр) амжилттай үүслээ.'))
