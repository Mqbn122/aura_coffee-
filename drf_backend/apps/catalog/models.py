from django.db import models
from django.contrib.auth.models import User


# ==========================================
# ЛАВЛАХ ХҮСНЭГТҮҮД (REFERENCE TABLES - 5+)
# ==========================================

class Category(models.Model):
    name = models.CharField('Нэр', max_length=100, unique=True)
    slug = models.SlugField(unique=True)
    description = models.TextField('Тайлбар', blank=True)
    image = models.ImageField('Зураг', upload_to='categories/', blank=True, null=True)
    sort_order = models.PositiveIntegerField('Дараалал', default=0)
    is_active = models.BooleanField('Идэвхтэй', default=True)

    class Meta:
        ordering = ['sort_order', 'id']
        verbose_name = 'Ангилал'
        verbose_name_plural = '1. Лавлах: Ангиллууд'

    def __str__(self):
        return self.name


class Branch(models.Model):
    name = models.CharField('Салбарын нэр', max_length=120, unique=True)
    address = models.CharField('Хаяг', max_length=255)
    phone = models.CharField('Утас', max_length=30)
    latitude = models.FloatField('Өргөрөг', default=47.9188)
    longitude = models.FloatField('Уртраг', default=106.9176)
    opening_time = models.CharField('Нээх цаг', max_length=10, default='08:00')
    closing_time = models.CharField('Хаах цаг', max_length=10, default='22:00')
    image = models.ImageField('Зураг', upload_to='branches/', blank=True, null=True)
    is_active = models.BooleanField('Нээлттэй эсэх', default=True)

    class Meta:
        verbose_name = 'Салбар'
        verbose_name_plural = '2. Лавлах: Салбарууд'

    def __str__(self):
        return self.name


class CoffeeBean(models.Model):
    ROAST_CHOICES = [
        ('light', 'Зөөлөн хууралт'),
        ('medium', 'Дунд хууралт'),
        ('dark', 'Гүн хууралт'),
    ]
    name = models.CharField('Үрний нэр', max_length=140, unique=True)
    origin_country = models.CharField('Гарал үүслийн улс', max_length=80, db_index=True)
    brand = models.CharField('Брэнд / Роастери', max_length=100, db_index=True)
    roast_level = models.CharField('Хууралтын зэрэг', max_length=20, choices=ROAST_CHOICES, default='medium')
    flavor_notes = models.CharField('Амтны нот', max_length=200)
    process_method = models.CharField('Боловсруулалт', max_length=100, default='Washed')
    altitude = models.CharField('Өндөрлөг', max_length=50, default='1,800m')
    description = models.TextField('Тайлбар', blank=True)

    class Meta:
        verbose_name = 'Кофены үр'
        verbose_name_plural = '3. Лавлах: Кофены үр (Улс & Брэнд)'

    def __str__(self):
        return f'{self.name} ({self.origin_country} · {self.brand})'


class ProductSize(models.Model):
    APPLIES_CHOICES = [('drink', 'Кофе'), ('bean', 'Кофены үр')]
    name = models.CharField(max_length=50)
    label_mn = models.CharField('Монгол нэршил', max_length=80)
    volume_ml = models.PositiveIntegerField('Хэмжээ (мл/гр)', default=250)
    extra_price = models.PositiveIntegerField('Нэмэлт үнэ', default=0)
    applies_to = models.CharField(max_length=10, choices=APPLIES_CHOICES, default='drink')

    class Meta:
        verbose_name = 'Хэмжээ'
        verbose_name_plural = '4. Лавлах: Хэмжээнүүд'

    def __str__(self):
        return self.label_mn


class MilkOption(models.Model):
    name = models.CharField('Сүүний нэр', max_length=80, unique=True)
    extra_price = models.PositiveIntegerField('Нэмэлт үнэ', default=0)

    class Meta:
        verbose_name = 'Сүүний сонголт'
        verbose_name_plural = '5. Лавлах: Сүүний сонголтууд'

    def __str__(self):
        return f'{self.name} (+{self.extra_price}₮)'


# ==========================================================
# БҮРТГЭЛИЙН БА ҮЙЛ АЖИЛЛАГААНЫ ХҮСНЭГТҮҮД (OPERATIONAL TABLES)
# ==========================================================

class CustomerProfile(models.Model):
    welcome_read = models.BooleanField(default=False)
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name='aura_profile')
    full_name = models.CharField('Бүтэн нэр', max_length=150)
    phone = models.CharField('Утас', max_length=30)
    loyalty_points = models.PositiveIntegerField('Оноо', default=0)

    class Meta:
        verbose_name = 'Хэрэглэгчийн профайл'
        verbose_name_plural = '6. Бүртгэл: Хэрэглэгчид'

    def __str__(self):
        return self.full_name


class Product(models.Model):
    TYPE_CHOICES = [('drink', 'Кофе'), ('bean', 'Савлагаатай үр')]
    TEMP_CHOICES = [('hot', 'Халуун'), ('iced', 'Хүйтэн'), ('both', 'Хоёулаа')]

    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name='products')
    coffee_bean = models.ForeignKey(CoffeeBean, on_delete=models.SET_NULL, null=True, blank=True, related_name='products')
    brand = models.CharField('Брэнд', max_length=100, db_index=True, default='AURA Roastery')
    origin_country = models.CharField('Гарал үүслийн улс', max_length=80, db_index=True, default='Этиоп')
    name = models.CharField('Нэр', max_length=150)
    description = models.TextField('Тайлбар', blank=True)
    flavor_notes = models.CharField('Амтны нот', max_length=200, blank=True)
    base_price = models.PositiveIntegerField('Үндсэн үнэ (₮)')
    image = models.ImageField('Зураг', upload_to='products/', blank=True, null=True)
    image_url = models.CharField('Зураг URL', max_length=300, blank=True)
    product_type = models.CharField('Төрөл', max_length=15, choices=TYPE_CHOICES, default='drink')
    roast_level = models.CharField('Хууралт', max_length=20, choices=CoffeeBean.ROAST_CHOICES, default='medium')
    temperature_option = models.CharField('Температур', max_length=10, choices=TEMP_CHOICES, default='both')
    rating = models.FloatField('Үнэлгээ', default=4.8)
    review_count = models.PositiveIntegerField('Сэтгэгдлийн тоо', default=0)
    is_available = models.BooleanField('Бэлэн эсэх', default=True)
    is_featured = models.BooleanField('Онцлох', default=False)
    discount_percent = models.PositiveIntegerField('Хямдрал (%)', default=0)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-is_featured', 'id']
        verbose_name = 'Бүтээгдэхүүн'
        verbose_name_plural = '7. Бүртгэл: Кофе & Үр'

    def __str__(self):
        return f'{self.name} ({self.brand} · {self.origin_country})'


class ProductVariant(models.Model):
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='variants')
    size_or_weight = models.CharField('Хэмжээ/Жин', max_length=60)
    price = models.PositiveIntegerField('Үнэ (₮)')
    sku = models.CharField('SKU код', max_length=60, unique=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        verbose_name = 'Бүтээгдэхүүний хувилбар'
        verbose_name_plural = '8. Бүртгэл: Хувилбарууд'

    def __str__(self):
        return f'{self.product.name} — {self.size_or_weight}'



class Order(models.Model):
    ORDER_TYPES = [('pickup', 'Салбараас авах'), ('delivery', 'Хүргэлт')]
    STATUS_CHOICES = [
        ('pending_payment', 'Төлбөр хүлээгдэж буй'),
        ('received', 'Захиалга хүлээн авсан'),
        ('confirmed', 'Баталгаажсан'),
        ('preparing', 'Бэлтгэж байна'),
        ('ready', 'Бэлэн болсон'),
        ('completed', 'Дууссан'),
        ('cancelled', 'Цуцлагдсан'),
    ]

    order_number = models.CharField('Захиалгын дугаар', max_length=40, unique=True)
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='orders')
    branch = models.ForeignKey(Branch, on_delete=models.PROTECT, related_name='orders')
    order_type = models.CharField('Төрөл', max_length=15, choices=ORDER_TYPES, default='pickup')
    pickup_time = models.CharField('Авах цаг', max_length=60, blank=True)
    delivery_address = models.CharField('Хүргэх хаяг', max_length=460, blank=True)
    delivery_phone = models.CharField('Утас', max_length=30, blank=True)
    subtotal = models.PositiveIntegerField('Дүн')
    delivery_fee = models.PositiveIntegerField('Хүргэлтийн хөлс', default=0)
    discount = models.PositiveIntegerField('Хөнгөлөлт', default=0)
    total_amount = models.PositiveIntegerField('Нийт дүн')
    status = models.CharField('Төлөв', max_length=20, choices=STATUS_CHOICES, default='received')
    payment_method = models.CharField('Төлбөрийн хэлбэр', max_length=80, default='Очихдоо төлөх')
    mdpay_invoice_id = models.CharField('MDPay нэхэмжлэл', max_length=40, blank=True)
    mdpay_pay_url = models.URLField('MDPay төлбөрийн линк', max_length=300, blank=True)
    mdpay_qr_code = models.TextField('MDPay QR (base64 PNG)', blank=True)
    paid_at = models.DateTimeField('Төлсөн огноо', null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-id']
        verbose_name = 'Захиалга'
        verbose_name_plural = '10. Бүртгэл: Захиалгууд'
        # Superuser энэ эрхийг Django admin → Хэрэглэгч → "Хэрэглэгчийн эрх"-ээс өгнө.
        permissions = [('manage_orders', 'Апп дээр бүх захиалгыг харж, төлөв солих')]

    def __str__(self):
        return f'{self.order_number} ({self.get_status_display()})'


class OrderItem(models.Model):
    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name='items')
    product_variant = models.ForeignKey(ProductVariant, on_delete=models.SET_NULL, null=True)
    product_name_snapshot = models.CharField(max_length=160)
    brand_snapshot = models.CharField(max_length=100, blank=True)
    origin_snapshot = models.CharField(max_length=80, blank=True)
    quantity = models.PositiveIntegerField(default=1)
    unit_price = models.PositiveIntegerField()
    selected_options = models.JSONField(default=dict)
    subtotal = models.PositiveIntegerField()

    class Meta:
        verbose_name = 'Захиалгын мөр'
        verbose_name_plural = '11. Бүртгэл: Захиалгын дэлгэрэнгүй'


class Favorite(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='favorites')
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='favorited_by')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('user', 'product')


class DeliveryAddress(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='delivery_addresses')
    label = models.CharField(max_length=60)
    address = models.CharField(max_length=255)
    phone = models.CharField(max_length=30)
    instructions = models.CharField(max_length=200, blank=True)
    is_default = models.BooleanField(default=False)


class Promotion(models.Model):
    title = models.CharField(max_length=150)
    description = models.TextField()
    discount_value = models.PositiveIntegerField(default=10)
    promo_code = models.CharField(max_length=30, unique=True)
    is_active = models.BooleanField(default=True)


class Review(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE)
    product = models.ForeignKey(Product, on_delete=models.CASCADE, related_name='reviews')
    rating = models.PositiveIntegerField('Од', default=5)
    comment = models.TextField('Сэтгэгдэл')
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at', '-id']
        verbose_name = 'Сэтгэгдэл'
        verbose_name_plural = 'Сэтгэгдлүүд'
        constraints = [
            # One opinion per person; writing again updates it.
            models.UniqueConstraint(fields=['user', 'product'], name='one_review_per_user_product'),
        ]

    def __str__(self):
        return f'{self.product.name} — {self.rating}★'


class LoyaltyTransaction(models.Model):
    user = models.ForeignKey(User, on_delete=models.CASCADE, related_name='loyalty_transactions')
    order = models.ForeignKey(Order, on_delete=models.SET_NULL, null=True, blank=True)
    points = models.IntegerField()
    transaction_type = models.CharField(max_length=20, default='earn')
    created_at = models.DateTimeField(auto_now_add=True)
