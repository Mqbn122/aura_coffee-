from django.contrib.auth.models import User
from django.db.models import Avg
from rest_framework import serializers
from .models import (
    Branch,
    Category,
    CoffeeBean,
    CustomerProfile,
    DeliveryAddress,
    Favorite,
    MilkOption,
    Order,
    OrderItem,
    Product,
    ProductSize,
    ProductVariant,
    Promotion,
    Review,
)


import re


def canonicalize_phone_mn(raw: str) -> str:
    digits = re.sub(r'\D', '', str(raw or ''))
    if len(digits) == 13 and digits.startswith('00976'):
        return digits[5:]
    if len(digits) == 11 and digits.startswith('976'):
        return digits[3:]
    return digits


class RegisterSerializer(serializers.Serializer):
    full_name = serializers.CharField(max_length=150)
    phone = serializers.CharField(max_length=30)
    email = serializers.EmailField(required=False, allow_blank=True, default='')
    password = serializers.CharField(min_length=6, write_only=True, trim_whitespace=False)

    def validate_phone(self, value):
        digits = canonicalize_phone_mn(value)
        if len(digits) < 8:
            raise serializers.ValidationError('Зөв утасны дугаар оруулна уу (8 орон).')
        for prof in CustomerProfile.objects.all().only('phone'):
            if canonicalize_phone_mn(prof.phone) == digits:
                raise serializers.ValidationError('Энэ утасны дугаар өмнө нь бүртгэгдсэн байна.')
        return digits



class ProfileEditSerializer(serializers.ModelSerializer):
    class Meta:
        model = CustomerProfile
        fields = ['full_name', 'phone', 'welcome_read']

    def validate_phone(self, value):
        phone = canonicalize_phone_mn(value)
        if len(phone) != 8:
            raise serializers.ValidationError('8 оронтой утасны дугаар оруулна уу.')
        others = CustomerProfile.objects.exclude(pk=self.instance.pk).values_list('phone', flat=True)
        if any(canonicalize_phone_mn(saved) == phone for saved in others):
            raise serializers.ValidationError('Энэ дугаар өөр бүртгэлд ашиглагдаж байна.')
        return phone


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = '__all__'


class BranchSerializer(serializers.ModelSerializer):
    class Meta:
        model = Branch
        fields = '__all__'


class CoffeeBeanSerializer(serializers.ModelSerializer):
    class Meta:
        model = CoffeeBean
        fields = '__all__'


class ProductSizeSerializer(serializers.ModelSerializer):
    class Meta:
        model = ProductSize
        fields = '__all__'


class MilkOptionSerializer(serializers.ModelSerializer):
    class Meta:
        model = MilkOption
        fields = '__all__'


class ProductVariantSerializer(serializers.ModelSerializer):
    class Meta:
        model = ProductVariant
        fields = ['id', 'size_or_weight', 'price', 'sku', 'is_active']


class ProductSerializer(serializers.ModelSerializer):
    category_slug = serializers.CharField(source='category.slug', read_only=True)
    category_name = serializers.CharField(source='category.name', read_only=True)
    bean_detail = CoffeeBeanSerializer(source='coffee_bean', read_only=True)
    variants = ProductVariantSerializer(many=True, read_only=True)
    # Real customer reviews, not a typed-in number. Null until the first one.
    rating = serializers.SerializerMethodField()
    review_count = serializers.SerializerMethodField()

    def get_rating(self, product):
        average = getattr(product, 'review_average', None)
        if average is None and not hasattr(product, 'review_total'):
            average = product.reviews.aggregate(value=Avg('rating'))['value']
        return None if average is None else round(average, 1)

    def get_review_count(self, product):
        total = getattr(product, 'review_total', None)
        return product.reviews.count() if total is None else total

    def to_representation(self, product):
        data = super().to_representation(product)
        # An image uploaded in the admin wins over the typed-in path,
        # because the app only reads image_url.
        if product.image:
            request = self.context.get('request')
            url = product.image.url
            data['image_url'] = request.build_absolute_uri(url) if request else url
        return data

    class Meta:
        model = Product
        fields = [
            'id',
            'category',
            'category_name',
            'category_slug',
            'coffee_bean',
            'bean_detail',
            'brand',
            'origin_country',
            'name',
            'description',
            'flavor_notes',
            'base_price',
            'image',
            'image_url',
            'product_type',
            'roast_level',
            'temperature_option',
            'rating',
            'review_count',
            'is_available',
            'is_featured',
            'variants',
        ]



class OrderItemSerializer(serializers.ModelSerializer):
    class Meta:
        model = OrderItem
        fields = '__all__'


class OrderSerializer(serializers.ModelSerializer):
    items = OrderItemSerializer(many=True, read_only=True)
    branch_address = serializers.CharField(source='branch.address', read_only=True)
    branch_name = serializers.CharField(source='branch.name', read_only=True)
    customer_name = serializers.SerializerMethodField()
    customer_phone = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = '__all__'

    def _profile(self, order):
        return getattr(order.user, 'aura_profile', None)

    def get_customer_name(self, order):
        profile = self._profile(order)
        return (profile.full_name if profile else '') or order.user.username

    def get_customer_phone(self, order):
        profile = self._profile(order)
        return (profile.phone if profile else '') or order.delivery_phone


class FavoriteSerializer(serializers.ModelSerializer):
    class Meta:
        model = Favorite
        fields = ['id', 'product', 'created_at']


class DeliveryAddressSerializer(serializers.ModelSerializer):
    class Meta:
        model = DeliveryAddress
        fields = '__all__'
        read_only_fields = ['user']


class PromotionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Promotion
        fields = '__all__'


class ReviewSerializer(serializers.ModelSerializer):
    # The profile name: usernames contain phone numbers.
    author = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()
    verified = serializers.SerializerMethodField()
    rating = serializers.IntegerField(min_value=1, max_value=5)
    comment = serializers.CharField(max_length=1000, allow_blank=True, required=False, default='')

    class Meta:
        model = Review
        fields = ['id', 'product', 'author', 'is_mine', 'verified', 'rating', 'comment', 'created_at']
        # The view updates an existing review instead of refusing a second one.
        validators = []

    def get_author(self, review):
        profile = getattr(review.user, 'aura_profile', None)
        return (profile.full_name.strip() if profile else '') or 'Хэрэглэгч'

    def get_is_mine(self, review):
        return review.user_id == self.context['request'].user.id

    def get_verified(self, review):
        verified = getattr(review, 'is_verified', None)
        if verified is None:
            verified = review_is_verified(review)
        return verified


def review_is_verified(review):
    return OrderItem.objects.filter(
        order__user_id=review.user_id, product_variant__product_id=review.product_id,
    ).exclude(order__status='cancelled').exists()
