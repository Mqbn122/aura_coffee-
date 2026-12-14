from django.contrib import admin
from django.utils.html import format_html
from .models import (
    Branch,
    Category,
    CoffeeBean,
    CustomerProfile,
    MilkOption,
    Order,
    OrderItem,
    Product,
    ProductSize,
    ProductVariant,
    Promotion,
    Review,
)


class ProductVariantInline(admin.TabularInline):
    model = ProductVariant
    extra = 1


@admin.register(Product)
class ProductAdmin(admin.ModelAdmin):
    list_display = ('thumb', 'name', 'category', 'brand', 'origin_country', 'base_price', 'product_type', 'is_available', 'is_featured')
    list_display_links = ('thumb', 'name')
    readonly_fields = ('thumb_large',)
    list_filter = ('category', 'brand', 'origin_country', 'product_type', 'roast_level', 'is_available')
    search_fields = ('name', 'brand', 'origin_country', 'flavor_notes')
    list_editable = ('base_price', 'is_available', 'is_featured')
    # Not used any more; hidden so nobody expects it to change prices.
    exclude = ('discount_percent',)
    inlines = [ProductVariantInline]

    def save_related(self, request, form, formsets, change):
        super().save_related(request, form, formsets, change)
        product = form.instance
        # The app orders by variant; a product without one cannot be ordered correctly.
        if not product.variants.exists():
            size = '250г' if product.product_type == 'bean' else 'Стандарт'
            ProductVariant.objects.create(
                product=product,
                size_or_weight=size,
                price=product.base_price,
                sku=f'AURA-{product.pk}-STD',
            )

    def _src(self, obj):
        if obj.image:
            return obj.image.url
        if obj.image_url.startswith(('http://', 'https://')):
            return obj.image_url
        return None

    @admin.display(description='Зураг')
    def thumb(self, obj):
        src = self._src(obj)
        return format_html('<img src="{}" style="height:40px;border-radius:6px">', src) if src else '—'

    @admin.display(description='Одоогийн зураг')
    def thumb_large(self, obj):
        src = self._src(obj)
        if src:
            return format_html('<img src="{}" style="max-height:180px;border-radius:10px">', src)
        if obj.image_url:
            return f'Апп доторх зураг: {obj.image_url} (шинэ зураг upload хийвэл түүнийг солино)'
        return '—'


@admin.register(CoffeeBean)
class CoffeeBeanAdmin(admin.ModelAdmin):
    list_display = ('name', 'origin_country', 'brand', 'roast_level', 'altitude')
    list_filter = ('origin_country', 'brand', 'roast_level')
    search_fields = ('name', 'origin_country', 'brand', 'flavor_notes')


@admin.register(Branch)
class BranchAdmin(admin.ModelAdmin):
    list_display = ('name', 'address', 'phone', 'opening_time', 'closing_time', 'is_active')
    list_editable = ('opening_time', 'closing_time', 'is_active')


class OrderItemInline(admin.TabularInline):
    model = OrderItem
    readonly_fields = ('product_name_snapshot', 'brand_snapshot', 'origin_snapshot', 'quantity', 'unit_price', 'subtotal')
    extra = 0


@admin.register(Order)
class OrderAdmin(admin.ModelAdmin):
    list_display = ('order_number', 'user', 'branch', 'order_type', 'total_amount', 'payment_method', 'status', 'created_at')
    list_filter = ('status', 'order_type', 'branch')
    list_editable = ('status',)
    search_fields = ('order_number', 'user__email')
    inlines = [OrderItemInline]


@admin.register(Review)
class ReviewAdmin(admin.ModelAdmin):
    list_display = ('product', 'user', 'rating', 'comment', 'created_at')
    list_filter = ('rating', 'product')
    search_fields = ('comment', 'product__name')


admin.site.register(Category)
admin.site.register(ProductSize)
admin.site.register(MilkOption)
admin.site.register(CustomerProfile)
admin.site.register(Promotion)
