from django.urls import path, include
from rest_framework.routers import DefaultRouter
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView
from .views import (
    BranchViewSet,
    CategoryViewSet,
    CoffeeBeanViewSet,
    DeliveryAddressViewSet,
    FavoriteViewSet,
    OrderViewSet,
    ProductViewSet,
    ReviewViewSet,
    dashboard_home,
    phone_login_view,
    profile_view,
    change_password,
    register_view,
)

router = DefaultRouter()
router.register('categories', CategoryViewSet)
router.register('beans', CoffeeBeanViewSet)
router.register('branches', BranchViewSet)
router.register('products', ProductViewSet)
router.register('orders', OrderViewSet, basename='orders')
router.register('favorites', FavoriteViewSet, basename='favorites')
router.register('addresses', DeliveryAddressViewSet, basename='addresses')
router.register('reviews', ReviewViewSet, basename='reviews')

urlpatterns = [
    path('auth/register/', register_view),
    path('auth/login/', phone_login_view),
    path('auth/token/refresh/', TokenRefreshView.as_view()),
    path('profile/password/', change_password),
    path('profile/', profile_view),
    path('dashboard/home/', dashboard_home),
    path('', include(router.urls)),
]
