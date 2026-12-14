from django.apps import AppConfig


class CatalogConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'apps.catalog'
    verbose_name = 'AURA COFFEE Каталог ба Захиалга'

    def ready(self):
        import apps.catalog.signals  # noqa
