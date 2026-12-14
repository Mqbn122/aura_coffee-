from django.contrib import admin
from django.views.generic import RedirectView
from django.urls import path, include, re_path
from django.views.static import serve
from django.conf import settings

admin.site.site_header = 'AURA COFFEE — Удирдлагын систем'
admin.site.site_title = 'AURA COFFEE Admin'
admin.site.index_title = 'Бүтээгдэхүүн, Үр, Салбар болон Захиалгын удирдлага'

urlpatterns = [
    path('', RedirectView.as_view(pattern_name='admin:index')),
    path('admin/', admin.site.urls),
    path('api/', include('apps.catalog.urls')),
    path('api-auth/', include('rest_framework.urls')),
    # Serve bundled product images (read-only on Vercel) even with DEBUG off.
    re_path(r'^media/(?P<path>.*)$', serve, {'document_root': settings.MEDIA_ROOT}),
]
