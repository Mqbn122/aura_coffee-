import random
from rest_framework.exceptions import ValidationError
from rest_framework.fields import IntegerField
from django.contrib.auth.models import User
from django.db import IntegrityError, transaction
from django.db.models import Avg, Count, Exists, OuterRef
from django.utils import timezone
from rest_framework import mixins, permissions, status, viewsets
from rest_framework.decorators import action, api_view, authentication_classes, permission_classes
from rest_framework.response import Response
from rest_framework_simplejwt.tokens import RefreshToken

from . import mdpay
from .filters import CoffeeBeanFilter, ProductFilter
from .models import (
    Branch,
    Category,
    CoffeeBean,
    CustomerProfile,
    DeliveryAddress,
    Favorite,
    LoyaltyTransaction,
    Order,
    OrderItem,
    Product,
    ProductVariant,
    Promotion,
    Review,
)
from .pricing import drink_options, milk_prices, unit_price as price_of
from .serializers import (
    BranchSerializer,
    CategorySerializer,
    CoffeeBeanSerializer,
    DeliveryAddressSerializer,
    FavoriteSerializer,
    OrderSerializer,
    ProductSerializer,
    PromotionSerializer,
    RegisterSerializer,
    ProfileEditSerializer,
    ReviewSerializer,
    canonicalize_phone_mn,
)


class IsAdminOrReadOnly(permissions.BasePermission):
    def has_permission(self, request, view):
        if request.method in permissions.SAFE_METHODS:
            return True
        return bool(request.user and request.user.is_staff)


@api_view(['POST'])
@permission_classes([permissions.AllowAny])
@authentication_classes([])
@transaction.atomic
def register_view(request):
    serializer = RegisterSerializer(data=request.data)
    serializer.is_valid(raise_exception=True)
    data = serializer.validated_data
    phone = data['phone']
    raw_email = (data.get('email') or '').strip().lower()
    email = raw_email if raw_email else f'u_{phone}@aura.local'
    username = f'u_{phone}'
    if User.objects.filter(username=username).exists():
        username = f'u_{phone}_{random.randint(100, 999)}'

    user = User.objects.create_user(
        username=username,
        email=email,
        password=data['password'],
    )
    profile = CustomerProfile.objects.create(
        user=user,
        full_name=data['full_name'].strip(),
        phone=phone,
        loyalty_points=0,
    )
    refresh = RefreshToken.for_user(user)
    return Response({
        'access': str(refresh.access_token),
        'refresh': str(refresh),
        'user': {
            'id': user.id,
            'full_name': profile.full_name,
            'email': user.email,
            'phone': profile.phone,
            'welcome_read': profile.welcome_read,
        },
    }, status=status.HTTP_201_CREATED)


@api_view(['POST'])
@permission_classes([permissions.AllowAny])
@authentication_classes([])
def phone_login_view(request):
    identifier = str(request.data.get('phone') or request.data.get('username') or request.data.get('email') or '').strip()
    password = str(request.data.get('password') or '')
    if not identifier or not password:
        return Response({'error': 'Утасны дугаар болон нууц үгээ оруулна уу.'}, status=status.HTTP_400_BAD_REQUEST)

    matched_user = None
    if '@' in identifier:
        candidates = list(User.objects.filter(email__iexact=identifier).order_by('-id'))
    else:
        digits = canonicalize_phone_mn(identifier)
        profiles = [
            p for p in CustomerProfile.objects.select_related('user').order_by('-id')
            if canonicalize_phone_mn(p.phone) == digits
        ]
        candidates = [p.user for p in profiles]
        if not candidates:
            candidates = list(User.objects.filter(username__iexact=identifier).order_by('-id'))

    for candidate in candidates:
        if candidate.is_active and candidate.check_password(password):
            matched_user = candidate
            break

    if not matched_user:
        return Response({'error': 'Утасны дугаар эсвэл нууц үг буруу байна.'}, status=status.HTTP_401_UNAUTHORIZED)

    profile, _ = CustomerProfile.objects.get_or_create(
        user=matched_user,
        defaults={'full_name': matched_user.username, 'phone': canonicalize_phone_mn(identifier)},
    )
    refresh = RefreshToken.for_user(matched_user)
    return Response({
        'access': str(refresh.access_token),
        'refresh': str(refresh),
        'user': {
            'id': matched_user.id,
            'full_name': profile.full_name,
            'email': matched_user.email,
            'phone': profile.phone,
            'welcome_read': profile.welcome_read,
        },
    })


@api_view(['GET', 'PATCH'])
@permission_classes([permissions.IsAuthenticated])
def profile_view(request):
    profile, _ = CustomerProfile.objects.get_or_create(
        user=request.user,
        defaults={'full_name': request.user.username, 'phone': ''},
    )
    if request.method == 'PATCH':
        edit = ProfileEditSerializer(profile, data=request.data, partial=True)
        edit.is_valid(raise_exception=True)
        edit.save()
    return Response({
        'id': request.user.id,
        'email': request.user.email,
        'full_name': profile.full_name,
        'phone': profile.phone,
        'loyalty_points': profile.loyalty_points,
        'welcome_read': profile.welcome_read,
        'can_manage_orders': can_manage_orders(request.user),
    })


@api_view(['POST'])
@permission_classes([permissions.IsAuthenticated])
def change_password(request):
    current = request.data.get('current_password')
    new = request.data.get('new_password')
    if not isinstance(current, str) or not request.user.check_password(current):
        raise ValidationError({'error': 'Одоогийн нууц үг буруу байна.'})
    if not isinstance(new, str) or len(new) < 6:
        raise ValidationError({'error': 'Шинэ нууц үг хамгийн багадаа 6 тэмдэгттэй байна.'})
    request.user.set_password(new)
    request.user.save(update_fields=['password'])
    return Response(status=204)


def with_reviews(products):
    return products.annotate(
        review_average=Avg('reviews__rating'),
        review_total=Count('reviews', distinct=True),
    )


@api_view(['GET'])
@permission_classes([permissions.AllowAny])
def dashboard_home(request):
    catalog = with_reviews(Product.objects.filter(category__is_active=True)).select_related(
        'category', 'coffee_bean'
    ).prefetch_related('variants').order_by('pk')
    products = ProductSerializer(catalog, many=True, context={'request': request}).data
    beans = CoffeeBean.objects.all()
    countries = sorted(set(Product.objects.values_list('origin_country', flat=True)))
    brands = sorted(set(Product.objects.values_list('brand', flat=True)))
    return Response({
        'categories': CategorySerializer(Category.objects.filter(is_active=True), many=True).data,
        'branches': BranchSerializer(Branch.objects.filter(is_active=True), many=True).data,
        'promotions': PromotionSerializer(Promotion.objects.filter(is_active=True), many=True).data,
        'products': products,
        'featured_products': [product for product in products if product['is_featured'] and product['is_available']][:6],
        'beans': CoffeeBeanSerializer(beans, many=True).data,
        'origin_countries': countries,
        'brands': brands,
        'drink_options': drink_options(),
    })


class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.filter(is_active=True)
    serializer_class = CategorySerializer
    permission_classes = [IsAdminOrReadOnly]


class CoffeeBeanViewSet(viewsets.ModelViewSet):
    queryset = CoffeeBean.objects.all()
    serializer_class = CoffeeBeanSerializer
    permission_classes = [IsAdminOrReadOnly]
    filterset_class = CoffeeBeanFilter
    search_fields = ['name', 'origin_country', 'brand', 'flavor_notes']


class BranchViewSet(viewsets.ModelViewSet):
    queryset = Branch.objects.filter(is_active=True)
    serializer_class = BranchSerializer
    permission_classes = [IsAdminOrReadOnly]


class ProductViewSet(viewsets.ModelViewSet):
    queryset = with_reviews(Product.objects.select_related('category', 'coffee_bean').prefetch_related('variants').all())
    serializer_class = ProductSerializer
    permission_classes = [IsAdminOrReadOnly]
    filterset_class = ProductFilter
    search_fields = ['name', 'description', 'flavor_notes', 'brand', 'origin_country']
    ordering_fields = ['base_price', 'review_average', 'review_total', 'created_at']

    @action(detail=True, methods=['get'], url_path='review-summary', permission_classes=[permissions.AllowAny])
    def review_summary(self, request, pk=None):
        product = self.get_object()
        reviews = product.reviews.all()
        stars = dict(reviews.order_by().values_list('rating').annotate(total=Count('id')))
        mine = None
        if request.user.is_authenticated:
            mine = reviews.filter(user=request.user).select_related('user__aura_profile').first()
        return Response({
            'average': None if product.review_average is None else round(product.review_average, 1),
            'count': product.review_total,
            'stars': {str(n): stars.get(n, 0) for n in range(5, 0, -1)},
            'mine': ReviewSerializer(mine, context={'request': request}).data if mine else None,
        })


MDPAY_METHOD = 'MDPay'


def award_loyalty_points(order):
    points = order.total_amount // 1000
    if points > 0:
        profile, _ = CustomerProfile.objects.get_or_create(user=order.user, defaults={'full_name': order.user.username, 'phone': ''})
        profile.loyalty_points += points
        profile.save()
        LoyaltyTransaction.objects.create(user=order.user, order=order, points=points, transaction_type='earn')


def create_numbered_order(**fields):
    """Creates the order, drawing another number if the first one is taken."""
    for _ in range(10):
        number = f'AURA-{timezone.localdate().year}-{random.randint(100000, 999999)}'
        try:
            # The savepoint keeps the surrounding order transaction usable.
            with transaction.atomic():
                return Order.objects.create(order_number=number, **fields)
        except IntegrityError:
            if not Order.objects.filter(order_number=number).exists():
                raise
    raise ValidationError({'error': 'Захиалгын дугаар үүсгэж чадсангүй. Дахин оролдоно уу.'})


def can_manage_orders(user):
    """Superuser эсвэл admin-аас "manage_orders" эрх авсан хэрэглэгч."""
    return bool(user and user.is_authenticated and user.has_perm('catalog.manage_orders'))


class CanManageOrders(permissions.BasePermission):
    message = 'Танд захиалга удирдах эрх байхгүй.'

    def has_permission(self, request, view):
        return can_manage_orders(request.user)


# Админ апп дээрээс тавьж болох төлөвүүд (төлбөр хүлээгдэж буй нь MDPay-ээр л солигдоно).
MANAGEABLE_STATUSES = {'received', 'confirmed', 'preparing', 'ready', 'completed', 'cancelled'}


class OrderViewSet(viewsets.ModelViewSet):
    serializer_class = OrderSerializer
    permission_classes = [permissions.IsAuthenticated]
    # Хэрэглэгч захиалгаа PATCH/DELETE-ээр өөрчилж (жишээ нь төлвөө "Бэлэн" болгож) чадахгүй.
    http_method_names = ['get', 'post', 'head', 'options']

    def get_queryset(self):
        orders = Order.objects.select_related('branch', 'user__aura_profile').prefetch_related('items')
        if self.action in ('manage', 'set_status'):
            return orders.all()
        # "Миний захиалгууд": админ ч гэсэн зөвхөн өөрийнхөө захиалгыг харна.
        return orders.filter(user=self.request.user)

    @action(detail=False, methods=['get'], permission_classes=[CanManageOrders])
    def manage(self, request):
        """Бүх хэрэглэгчийн захиалга (эрхтэй админд)."""
        page = self.paginate_queryset(self.get_queryset())
        return self.get_paginated_response(self.get_serializer(page, many=True).data)

    @action(detail=True, methods=['post'], url_path='set-status', permission_classes=[CanManageOrders])
    def set_status(self, request, pk=None):
        new_status = request.data.get('status')
        if new_status not in MANAGEABLE_STATUSES:
            raise ValidationError({'error': 'Буруу төлөв.'})
        pk = self.get_object().pk
        with transaction.atomic():
            # Plain row lock: Postgres refuses FOR UPDATE across the profile outer join.
            order = Order.objects.select_for_update().get(pk=pk)
            if order.status == 'pending_payment':
                raise ValidationError({'error': 'Төлбөр төлөгдөөгүй захиалгын төлвийг солих боломжгүй.'})
            order.status = new_status
            order.save(update_fields=['status', 'updated_at'])
        return Response(self.get_serializer(self.get_queryset().get(pk=pk)).data)

    @transaction.atomic
    def create(self, request, *args, **kwargs):
        items_data = request.data.get('items', [])
        branch_id = request.data.get('branch_id')
        order_type = request.data.get('order_type', 'pickup')

        if not items_data or not branch_id:
            return Response({'error': 'Салбар болон бүтээгдэхүүнээ сонгоно уу.'}, status=400)

        delivery_address = ''
        delivery_phone = ''
        if order_type == 'delivery':
            address_id = request.data.get('delivery_address_id')
            if address_id is not None:
                pk = IntegerField(min_value=1, max_value=2**63 - 1).run_validation(address_id)
                saved = DeliveryAddress.objects.filter(user=request.user, pk=pk).first()
                if saved is None:
                    raise ValidationError({'error': 'Сонгосон хаяг олдсонгүй. Өөр хаяг сонгоно уу.'})
                delivery_address = ' · '.join(filter(None, [saved.address, saved.instructions]))
                delivery_phone = saved.phone
            else:
                delivery_address = str(request.data.get('delivery_address') or '').strip()
                delivery_phone = str(request.data.get('delivery_phone') or '').strip()
            if not delivery_address or len(delivery_address) > 460 or len(canonicalize_phone_mn(delivery_phone)) != 8 or len(delivery_phone) > 30:
                raise ValidationError({'error': 'Хүргүүлэх хаяг болон 8 оронтой утсаа оруулна уу.'})

        branch = Branch.objects.filter(id=branch_id, is_active=True).first()
        if not branch:
            return Response({'error': 'Салбар олдсонгүй.'}, status=400)

        milks = milk_prices()
        subtotal = 0
        prepared_items = []

        for item in items_data:
            variant = ProductVariant.objects.select_related('product').filter(id=item['variant_id'], is_active=True).first()
            if not variant or not variant.product.is_available:
                raise ValidationError({'error': 'Сонгосон бүтээгдэхүүн боломжгүй байна.'})

            qty = max(1, int(item.get('quantity', 1)))

            opts = item.get('options') or {}
            unit_price = price_of(variant, opts, milks)
            line_total = unit_price * qty
            subtotal += line_total

            prepared_items.append((variant, qty, unit_price, opts, line_total))

        delivery_fee = 4500 if (order_type == 'delivery' and subtotal < 45000) else 0
        total_amount = subtotal + delivery_fee
        pay_online = request.data.get('payment_method') == MDPAY_METHOD

        order = create_numbered_order(
            user=request.user,
            branch=branch,
            order_type=order_type,
            pickup_time=request.data.get('pickup_time', ''),
            delivery_address=delivery_address,
            delivery_phone=delivery_phone,
            subtotal=subtotal,
            delivery_fee=delivery_fee,
            total_amount=total_amount,
            payment_method=MDPAY_METHOD if pay_online else 'Очихдоо төлөх',
            status='pending_payment' if pay_online else 'received',
        )

        for variant, qty, unit_price, opts, line_total in prepared_items:
            OrderItem.objects.create(
                order=order,
                product_variant=variant,
                product_name_snapshot=variant.product.name,
                brand_snapshot=variant.product.brand,
                origin_snapshot=variant.product.origin_country,
                quantity=qty,
                unit_price=unit_price,
                selected_options=opts,
                subtotal=line_total,
            )

        if pay_online:
            # Raising here rolls the whole order back, so no unpaid order is left behind.
            try:
                invoice = mdpay.create_invoice(
                    total_amount,
                    description=f'Aura Coffee · {order.order_number}',
                    reference=order.order_number,
                )
            except mdpay.MDPayError as e:
                raise ValidationError({'error': f'Төлбөрийн нэхэмжлэл үүсгэж чадсангүй: {e}'})
            order.mdpay_invoice_id = invoice['invoice_id']
            order.mdpay_pay_url = mdpay.pay_url(invoice['invoice_id'])
            # MDPay-ийн QR зураг preview домэйн рүү заадаг тул хадгалахгүй;
            # Flutter QR-ийг дээрх зөв линкээс өөрөө зурна.
            order.mdpay_qr_code = ''
            order.save(update_fields=['mdpay_invoice_id', 'mdpay_pay_url', 'mdpay_qr_code'])
        else:
            award_loyalty_points(order)

        return Response(OrderSerializer(order).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=['get', 'post'])
    def payment(self, request, pk=None):
        """GET: MDPay дээрх төлөвийг шалгаад захиалгыг шинэчилнэ. POST: төлбөрийг цуцална."""
        order = self.get_object()
        if order.status != 'pending_payment' or not order.mdpay_invoice_id:
            return Response(OrderSerializer(order).data)
        try:
            state = mdpay.invoice_state(mdpay.get_status(order.mdpay_invoice_id))
        except mdpay.MDPayError as e:
            return Response({'error': str(e)}, status=status.HTTP_502_BAD_GATEWAY)
        # Merchant API has no cancel endpoint: if it isn't paid yet, cancel the
        # order on our side; the MDPay invoice simply expires after 24h.
        if request.method == 'POST' and state != 'PAID':
            state = 'CANCELLED'

        with transaction.atomic():
            # Lock the row so two polls cannot both award points.
            order = Order.objects.select_for_update().get(pk=order.pk)
            if order.status == 'pending_payment':
                if state == 'PAID':
                    order.status = 'received'
                    order.paid_at = timezone.now()
                    order.save(update_fields=['status', 'paid_at', 'updated_at'])
                    award_loyalty_points(order)
                elif state in ('CANCELLED', 'EXPIRED'):
                    order.status = 'cancelled'
                    order.save(update_fields=['status', 'updated_at'])
        return Response(OrderSerializer(order).data)


class FavoriteViewSet(viewsets.ModelViewSet):
    serializer_class = FavoriteSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return Favorite.objects.filter(user=self.request.user).order_by('id')

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        favorite, created = Favorite.objects.get_or_create(
            user=request.user, product=serializer.validated_data['product']
        )
        return Response(self.get_serializer(favorite).data, status=201 if created else 200)


class DeliveryAddressViewSet(viewsets.ModelViewSet):
    serializer_class = DeliveryAddressSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return DeliveryAddress.objects.filter(user=self.request.user).order_by('-is_default', 'id')

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class ReviewViewSet(
    mixins.ListModelMixin,
    mixins.CreateModelMixin,
    mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    """Everyone reads; members may write, rewrite or delete their own."""

    serializer_class = ReviewSerializer
    permission_classes = [permissions.IsAuthenticatedOrReadOnly]
    filterset_fields = ['product']
    ordering_fields = ['created_at', 'rating']

    def get_queryset(self):
        bought = OrderItem.objects.filter(
            order__user=OuterRef('user'), product_variant__product=OuterRef('product'),
        ).exclude(order__status='cancelled')
        reviews = Review.objects.select_related('user__aura_profile').annotate(is_verified=Exists(bought))
        if self.action == 'destroy' and not self.request.user.is_staff:
            return reviews.filter(user=self.request.user)
        return reviews

    def create(self, request, *args, **kwargs):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data
        review, created = Review.objects.update_or_create(
            user=request.user,
            product=data['product'],
            defaults={'rating': data['rating'], 'comment': data['comment'].strip()},
        )
        return Response(
            self.get_serializer(review).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )
