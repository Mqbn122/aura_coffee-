import django_filters
from .models import CoffeeBean, Product


class CoffeeBeanFilter(django_filters.FilterSet):
    origin_country = django_filters.CharFilter(field_name='origin_country', lookup_expr='iexact')
    brand = django_filters.CharFilter(field_name='brand', lookup_expr='iexact')
    roast_level = django_filters.CharFilter(field_name='roast_level', lookup_expr='iexact')

    class Meta:
        model = CoffeeBean
        fields = ['origin_country', 'brand', 'roast_level']


class ProductFilter(django_filters.FilterSet):
    min_price = django_filters.NumberFilter(field_name='base_price', lookup_expr='gte')
    max_price = django_filters.NumberFilter(field_name='base_price', lookup_expr='lte')
    origin_country = django_filters.CharFilter(field_name='origin_country', lookup_expr='iexact')
    brand = django_filters.CharFilter(field_name='brand', lookup_expr='iexact')
    roast_level = django_filters.CharFilter(field_name='roast_level', lookup_expr='iexact')
    product_type = django_filters.CharFilter(field_name='product_type', lookup_expr='iexact')
    temperature = django_filters.CharFilter(field_name='temperature_option', lookup_expr='iexact')
    available = django_filters.BooleanFilter(field_name='is_available')
    category = django_filters.NumberFilter(field_name='category_id')

    class Meta:
        model = Product
        fields = [
            'category',
            'product_type',
            'origin_country',
            'brand',
            'roast_level',
            'available',
        ]
