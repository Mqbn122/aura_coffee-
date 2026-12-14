from django.test import TestCase
from rest_framework.test import APIClient
from apps.catalog.models import Category, CoffeeBean, Product


class ProductFilterApiTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.cat = Category.objects.create(name='Кофены үр', slug='coffee-beans')
        self.bean = CoffeeBean.objects.create(
            name='Ethiopia Yirgacheffe',
            origin_country='Этиоп',
            brand='Blue Bottle',
            roast_level='light',
            flavor_notes='Бергамот, мэлрэг',
        )
        Product.objects.create(
            category=self.cat,
            coffee_bean=self.bean,
            brand='Blue Bottle',
            origin_country='Этиоп',
            name='Ethiopia Yirgacheffe 250g',
            base_price=42000,
            product_type='bean',
            roast_level='light',
        )

    def test_filter_beans_by_country_and_brand(self):
        res = self.client.get('/api/products/', {
            'product_type': 'bean',
            'origin_country': 'Этиоп',
            'brand': 'Blue Bottle',
        })
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.data['count'], 1)
        self.assertEqual(res.data['results'][0]['brand'], 'Blue Bottle')

    def test_admin_price_change_reaches_full_menu(self):
        from django.contrib.auth import get_user_model
        from django.urls import reverse

        admin = get_user_model().objects.create_superuser(
            username='catalog-manager', password='test-only-password'
        )
        self.client.force_login(admin)
        product = Product.objects.get()
        response = self.client.post(reverse('admin:catalog_product_changelist'), {
            'form-TOTAL_FORMS': 1,
            'form-INITIAL_FORMS': 1,
            'form-0-id': product.pk,
            'form-0-base_price': 43500,
            'form-0-is_available': 'on',
            '_save': 'Save',
        })
        self.assertEqual(response.status_code, 302)
        self.client.logout()
        dashboard = self.client.get('/api/dashboard/home/').json()
        self.assertEqual(dashboard['products'][0]['base_price'], 43500)
        self.assertEqual(dashboard['products'][0]['category_slug'], 'coffee-beans')
        self.assertEqual(dashboard['featured_products'], [])


class AccountFlowTests(TestCase):
    def test_guest_and_returning_customer(self):
        from apps.catalog.models import Branch, Favorite, Order, ProductVariant

        client = APIClient()
        category = Category.objects.create(name='Кофе', slug='coffee')
        product = Product.objects.create(category=category, name='Латте', base_price=9000)
        variant = ProductVariant.objects.create(product=product, price=9000, sku='LATTE-M')
        branch = Branch.objects.create(name='Төв')
        order = {'branch_id': branch.pk, 'items': [{'variant_id': variant.pk, 'quantity': 1}]}
        favorite = {'product': product.pk}
        self.assertEqual(client.post('/api/orders/', order, format='json').status_code, 401)
        self.assertEqual(client.post('/api/favorites/', favorite).status_code, 401)
        self.assertFalse(Order.objects.exists())
        self.assertFalse(Favorite.objects.exists())

        client.credentials(HTTP_AUTHORIZATION='Bearer expired')
        account = {'full_name': 'Хүслэн', 'phone': '+976 9911-2233', 'password': ' CoffeePass7 '}
        signup = client.post('/api/auth/register/', account)
        self.assertEqual(signup.status_code, 201, signup.data)
        login = client.post('/api/auth/login/', {'phone': '99112233', 'password': account['password']})
        self.assertEqual(login.status_code, 200, login.data)
        self.assertEqual(login.data['user']['id'], signup.data['user']['id'])
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + login.data['access'])
        saved = client.post('/api/favorites/', favorite)
        self.assertEqual(saved.status_code, 201, saved.data)
        self.assertEqual(client.post('/api/orders/', order, format='json').status_code, 201)

        returning = APIClient()
        result = returning.post('/api/auth/login/', {'phone': '0097699112233', 'password': account['password']})
        returning.credentials(HTTP_AUTHORIZATION='Bearer ' + result.data['access'])
        self.assertEqual(returning.get('/api/favorites/').data['results'][0]['product'], product.pk)
        self.assertEqual(returning.get('/api/orders/').data['count'], 1)
        second = client.post('/api/auth/register/', {**account, 'phone': '88112233'})
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + second.data['access'])
        self.assertEqual(client.get('/api/favorites/').data['count'], 0)
        self.assertEqual(client.get('/api/orders/').data['count'], 0)
        self.assertEqual(returning.delete(f"/api/favorites/{saved.data['id']}/").status_code, 204)

    def test_member_profile_changes_persist_across_login(self):
        client = APIClient()
        account = {'full_name': 'Болд', 'phone': '88112233', 'password': 'Coffee123'}
        signup = client.post('/api/auth/register/', account)
        self.assertFalse(signup.data['user']['welcome_read'])
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + signup.data['access'])
        update = client.patch('/api/profile/', {'full_name': 'Бат', 'phone': '99112233', 'welcome_read': True}, format='json')
        self.assertEqual(update.status_code, 200)
        address = {'label': 'Гэр', 'address': 'СБД, 1-р хороо', 'phone': '99112233', 'instructions': '2-р орц'}
        self.assertEqual(client.post('/api/addresses/', address).status_code, 201)
        password = {'current_password': 'wrong', 'new_password': 'NewCoffee123'}
        self.assertEqual(client.post('/api/profile/password/', password).status_code, 400)
        password['current_password'] = account['password']
        self.assertEqual(client.post('/api/profile/password/', password).status_code, 204)
        client.credentials()
        login = client.post('/api/auth/login/', {'phone': '99112233', 'password': 'NewCoffee123'})
        self.assertEqual(login.status_code, 200)
        self.assertTrue(login.data['user']['welcome_read'])
        self.assertEqual(login.data['user']['full_name'], 'Бат')
        client.credentials(HTTP_AUTHORIZATION='Bearer ' + login.data['access'])
        self.assertEqual(client.get('/api/addresses/').data['results'][0]['instructions'], '2-р орц')

    def test_saved_address_edit_select_delete(self):
        from django.contrib.auth import get_user_model
        from apps.catalog.models import Branch, Order, ProductVariant

        user = get_user_model().objects.create_user(username='buyer')
        other = get_user_model().objects.create_user(username='another-buyer')
        client = APIClient()
        client.force_authenticate(user=user)
        first = client.post('/api/addresses/', {'label': 'Гэр', 'address': '1-р байр', 'phone': '99112233'})
        second = client.post('/api/addresses/', {'label': 'Оффис', 'address': '2-р байр', 'phone': '88112233'})
        url = f"/api/addresses/{second.data['id']}/"
        self.assertEqual(client.patch(url, {'address': '3-р байр', 'instructions': '2-р орц'}).status_code, 200)
        branch = Branch.objects.create(name='Төв')
        category = Category.objects.create(name='Кофе', slug='coffee')
        product = Product.objects.create(category=category, name='Латте', base_price=9000)
        variant = ProductVariant.objects.create(product=product, price=9000, sku='LATTE-M')
        order = {'branch_id': branch.pk, 'order_type': 'delivery', 'delivery_address_id': second.data['id'],
                 'items': [{'variant_id': variant.pk, 'quantity': 1}]}
        client.force_authenticate(user=other)
        self.assertEqual(client.patch(url, {'label': 'Test'}).status_code, 404)
        self.assertEqual(client.delete(url).status_code, 404)
        self.assertEqual(client.post('/api/orders/', order, format='json').status_code, 400)
        client.force_authenticate(user=user)
        self.assertEqual(client.post('/api/orders/', order, format='json').status_code, 201)
        self.assertEqual(client.delete(url).status_code, 204)
        self.assertEqual(client.post('/api/orders/', order, format='json').status_code, 400)
        historical = Order.objects.get()
        self.assertEqual(historical.delivery_address, '3-р байр · 2-р орц')
        self.assertEqual(historical.delivery_phone, '88112233')
        self.assertEqual(client.get('/api/addresses/').data['results'][0]['id'], first.data['id'])

    def test_pickup_uses_chosen_active_branch(self):
        from django.contrib.auth import get_user_model
        from apps.catalog.models import Branch, ProductVariant

        client = APIClient()
        client.force_authenticate(user=get_user_model().objects.create_user(username='pickup-buyer'))
        Branch.objects.create(name='Төв')
        chosen = Branch.objects.create(name='Яармаг', address='Наадамчдын зам')
        category = Category.objects.create(name='Кофе', slug='coffee')
        product = Product.objects.create(category=category, name='Латте', base_price=9000)
        variant = ProductVariant.objects.create(product=product, price=9000, sku='LATTE-M')
        data = {'order_type': 'pickup', 'items': [{'variant_id': variant.pk, 'quantity': 1}]}
        self.assertEqual(client.post('/api/orders/', data, format='json').status_code, 400)
        data['branch_id'] = chosen.pk
        response = client.post('/api/orders/', data, format='json')
        self.assertEqual(response.status_code, 201)
        saved = client.get('/api/orders/').data['results'][0]
        self.assertEqual((saved['branch'], saved['branch_name'], saved['branch_address']),
                         (chosen.pk, chosen.name, chosen.address))
        chosen.is_active = False
        chosen.save()
        self.assertEqual(client.post('/api/orders/', data, format='json').status_code, 400)


class OrderPricingTests(TestCase):
    """The order must cost exactly what the app showed."""

    def setUp(self):
        from django.contrib.auth import get_user_model
        from apps.catalog.models import Branch, MilkOption, ProductVariant

        self.client = APIClient()
        self.client.force_authenticate(user=get_user_model().objects.create_user(username='pricing-buyer'))
        self.branch = Branch.objects.create(name='Төв')
        category = Category.objects.create(name='Кофе', slug='coffee')
        self.latte = Product.objects.create(category=category, name='Латте', base_price=8000)
        self.variant = ProductVariant.objects.create(product=self.latte, price=8000, sku='LATTE-P')
        beans = Product.objects.create(category=category, name='Үр', base_price=30000, product_type='bean')
        self.beans = ProductVariant.objects.create(product=beans, price=30000, sku='BEAN-P')
        MilkOption.objects.create(name='Энгийн сүү', extra_price=0)
        MilkOption.objects.create(name='Овъёос сүү (Oat)', extra_price=2000)

    def order(self, options=None, variant=None, **extra):
        return self.client.post('/api/orders/', {
            'branch_id': self.branch.pk,
            'order_type': 'pickup',
            'items': [{'variant_id': (variant or self.variant).pk, 'quantity': 1,
                       **({} if options is None else {'options': options})}],
            **extra,
        }, format='json')

    def total(self, *args, **kwargs):
        response = self.order(*args, **kwargs)
        self.assertEqual(response.status_code, 201, response.data)
        return response.data['total_amount']

    def test_every_advertised_option_is_charged(self):
        advertised = self.client.get('/api/dashboard/home/').data['drink_options']
        keys = {'milks': 'milkName', 'syrups': 'syrupName', 'packaging': 'packagingName'}
        checked = 0
        for group, field in keys.items():
            for option in advertised[group]:
                self.assertEqual(self.total({field: option['name']}), 8000 + option['extra_price'], option)
                checked += 1
        self.assertGreaterEqual(checked, 10)

    def test_options_add_up(self):
        self.assertEqual(self.total({
            'milkName': 'Овъёос сүү (Oat)', 'syrupName': 'Карамель сироп',
            'packagingName': 'Давхар ханатай термо аяга', 'extraShots': 2,
        }), 8000 + 2000 + 1200 + 500 + 3000)

    def test_no_milk_is_offered_and_free(self):
        names = [m['name'] for m in self.client.get('/api/dashboard/home/').data['drink_options']['milks']]
        self.assertEqual(names, ['Энгийн сүү', 'Овъёос сүү (Oat)', 'Сүүгүй'])
        self.assertEqual(self.total({'milkName': 'Сүүгүй'}), 8000)

    def test_admin_milk_price_change_applies(self):
        from apps.catalog.models import MilkOption
        MilkOption.objects.filter(name='Овъёос сүү (Oat)').update(extra_price=2500)
        self.assertEqual(self.total({'milkName': 'Овъёос сүү (Oat)'}), 10500)

    def test_old_discount_values_no_longer_change_prices(self):
        self.latte.discount_percent = 10
        self.latte.save()
        self.assertEqual(self.total({'syrupName': 'Ваниль сироп'}), 8000 + 1200)
        self.assertNotIn('discount_percent', self.client.get('/api/dashboard/home/').data['products'][0])

    def test_missing_options_cost_nothing_extra(self):
        self.assertEqual(self.total(), 8000)
        self.assertEqual(self.total({}), 8000)

    def test_beans_ignore_drink_options(self):
        self.assertEqual(self.total({'syrupName': 'Карамель сироп', 'extraShots': 2}, variant=self.beans), 30000)

    def test_unknown_options_are_refused_not_given_away(self):
        from apps.catalog.models import Order
        for bad in ({'syrupName': 'Алтан сироп'}, {'milkName': 'Овьёосны сүү'},
                    {'packagingName': 'x'}, {'extraShots': 'abc'}, {'syrupName': ['x']}, 'text'):
            self.assertEqual(self.order(bad).status_code, 400, bad)
        self.assertEqual(Order.objects.count(), 0)

    def test_taken_order_number_is_replaced(self):
        from unittest.mock import patch
        from apps.catalog.models import Order

        # The second order draws the first one's number twice before a free one.
        with patch('apps.catalog.views.random.randint', side_effect=[111111, 111111, 111111, 222222]):
            first = self.order()
            second = self.order()
        self.assertEqual([first.status_code, second.status_code], [201, 201])
        self.assertTrue(first.data['order_number'].endswith('-111111'))
        self.assertTrue(second.data['order_number'].endswith('-222222'))
        self.assertEqual(Order.objects.count(), 2)
        self.assertEqual(first.data['items'][0]['subtotal'], 8000)

    def test_order_number_uses_the_local_year(self):
        from datetime import date
        from unittest.mock import patch

        with patch('apps.catalog.views.timezone.localdate', return_value=date(2031, 1, 1)):
            self.assertTrue(self.order().data['order_number'].startswith('AURA-2031-'))


class ReviewTests(TestCase):
    def setUp(self):
        from django.contrib.auth import get_user_model
        from apps.catalog.models import CustomerProfile

        users = get_user_model().objects
        self.anu = users.create_user(username='u_99112233_555')
        CustomerProfile.objects.create(user=self.anu, full_name='Ану', phone='99112233')
        self.bat = users.create_user(username='u_88112233_555')
        CustomerProfile.objects.create(user=self.bat, full_name='Бат', phone='88112233')
        self.staff = users.create_user(username='boss', is_staff=True)
        category = Category.objects.create(name='Кофе', slug='coffee')
        self.latte = Product.objects.create(category=category, name='Латте', base_price=9000, rating=4.9, is_featured=True)
        self.beans = Product.objects.create(category=category, name='Үр', base_price=30000, product_type='bean')

    def as_user(self, user):
        client = APIClient()
        if user:
            client.force_authenticate(user=user)
        return client

    def write(self, user, rating, comment='Сайхан', product=None):
        return self.as_user(user).post('/api/reviews/', {
            'product': (product or self.latte).pk, 'rating': rating, 'comment': comment}, format='json')

    def listing(self, user, product=None):
        return self.as_user(user).get('/api/reviews/', {'product': (product or self.latte).pk})

    def test_everyone_reads_but_only_members_write(self):
        self.assertEqual(self.write(self.anu, 5, 'Гоё амттай').status_code, 201)
        rows = self.listing(self.bat).data['results']
        self.assertEqual([(r['author'], r['rating'], r['comment'], r['is_mine']) for r in rows],
                         [('Ану', 5, 'Гоё амттай', False)])
        self.assertTrue(self.listing(self.anu).data['results'][0]['is_mine'])
        guest = self.listing(None)
        self.assertEqual(guest.status_code, 200)
        self.assertEqual([(r['author'], r['comment'], r['is_mine']) for r in guest.data['results']],
                         [('Ану', 'Гоё амттай', False)])
        self.assertEqual(self.write(None, 5).status_code, 401)

    def test_phone_numbers_never_leak(self):
        self.write(self.anu, 5)
        for reader in (self.bat, None):
            self.assertNotIn('99112233', self.listing(reader).content.decode())

    def test_works_for_beans_and_stays_per_product(self):
        self.write(self.anu, 4, product=self.beans)
        self.assertEqual(self.listing(self.bat, self.beans).data['count'], 1)
        self.assertEqual(self.listing(self.bat, self.latte).data['count'], 0)

    def test_writing_again_updates_instead_of_stuffing(self):
        from apps.catalog.models import Review
        self.assertEqual(self.write(self.anu, 2, 'Муу').status_code, 201)
        self.assertEqual(self.write(self.anu, 4, 'Дажгүй болсон').status_code, 200)
        review = Review.objects.get()
        self.assertEqual((review.rating, review.comment), (4, 'Дажгүй болсон'))

    def test_bad_input_is_refused(self):
        from apps.catalog.models import Review
        for rating in (0, 6, -1, 'abc', None):
            self.assertEqual(self.write(self.anu, rating).status_code, 400, rating)
        self.assertEqual(self.write(self.anu, 5, 'х' * 1001).status_code, 400)
        self.assertEqual(Review.objects.count(), 0)
        self.assertEqual(self.write(self.anu, 5, '').status_code, 201)

    def test_only_the_author_or_staff_can_remove(self):
        pk = self.write(self.anu, 5).data['id']
        url = f'/api/reviews/{pk}/'
        self.assertEqual(self.as_user(self.bat).delete(url).status_code, 404)
        self.assertEqual(self.as_user(self.bat).patch(url, {'rating': 1}).status_code, 405)
        self.assertEqual(self.as_user(None).delete(url).status_code, 401)
        self.assertEqual(self.as_user(self.anu).delete(url).status_code, 204)
        pk = self.write(self.anu, 1).data['id']
        self.assertEqual(self.as_user(self.staff).delete(f'/api/reviews/{pk}/').status_code, 204)

    def test_author_cannot_be_forged(self):
        from apps.catalog.models import Review
        self.as_user(self.bat).post('/api/reviews/', {
            'product': self.latte.pk, 'rating': 1, 'user': self.anu.pk}, format='json')
        self.assertEqual(Review.objects.get().user, self.bat)

    def test_stars_are_real_and_public(self):
        def product():
            return self.as_user(None).get('/api/dashboard/home/').data['featured_products'][0]
        self.assertEqual((product()['rating'], product()['review_count']), (None, 0))
        self.write(self.anu, 5)
        self.write(self.bat, 4)
        self.assertEqual((product()['rating'], product()['review_count']), (4.5, 2))
        listed = self.as_user(None).get(f'/api/products/{self.latte.pk}/').data
        self.assertEqual((listed['rating'], listed['review_count']), (4.5, 2))
        summary = self.as_user(None).get(f'/api/products/{self.latte.pk}/review-summary/').data
        self.assertEqual((summary['average'], summary['count'], summary['mine']), (4.5, 2, None))
        self.assertEqual(summary['stars'], {'5': 1, '4': 1, '3': 0, '2': 0, '1': 0})
        mine = self.as_user(self.bat).get(f'/api/products/{self.latte.pk}/review-summary/').data['mine']
        self.assertEqual((mine['rating'], mine['author']), (4, 'Бат'))

    def test_verified_means_bought_and_not_cancelled(self):
        from apps.catalog.models import Branch, Order, OrderItem, ProductVariant
        variant = ProductVariant.objects.create(product=self.latte, price=9000, sku='R-1')
        order = Order.objects.create(order_number='R-1', user=self.anu, branch=Branch.objects.create(name='Төв'),
                                     subtotal=9000, total_amount=9000)
        OrderItem.objects.create(order=order, product_variant=variant, quantity=1, unit_price=9000, subtotal=9000,
                                 product_name_snapshot='Латте', brand_snapshot='', origin_snapshot='')
        self.assertTrue(self.write(self.anu, 5).data['verified'])
        self.write(self.bat, 5)
        self.assertEqual({r['author']: r['verified'] for r in self.listing(self.bat).data['results']},
                         {'Ану': True, 'Бат': False})
        order.status = 'cancelled'
        order.save()
        self.assertFalse(any(r['verified'] for r in self.listing(self.bat).data['results']))

    def test_listing_does_not_query_per_review(self):
        from django.contrib.auth import get_user_model
        from apps.catalog.models import Review
        client = self.as_user(self.bat)
        self.write(self.anu, 5)
        with self.assertNumQueries(3):
            client.get('/api/reviews/', {'product': self.latte.pk})
        for n in range(8):
            Review.objects.create(user=get_user_model().objects.create_user(username=f'x{n}'),
                                  product=self.latte, rating=3, comment='')
        with self.assertNumQueries(3):
            client.get('/api/reviews/', {'product': self.latte.pk})


class OrderManagementTests(TestCase):
    """Only users holding catalog.manage_orders see every order and move its status."""

    def setUp(self):
        from django.contrib.auth import get_user_model
        from django.contrib.auth.models import Permission
        from apps.catalog.models import Branch, CustomerProfile, Order

        users = get_user_model().objects
        self.customer = users.create_user(username='u_99112233_1')
        CustomerProfile.objects.create(user=self.customer, full_name='Ану', phone='99112233')
        self.barista = users.create_user(username='barista')
        self.barista.user_permissions.add(Permission.objects.get(codename='manage_orders'))
        self.boss = users.create_superuser(username='boss', password='x')
        self.staff_only = users.create_user(username='staff', is_staff=True)
        branch = Branch.objects.create(name='AURA Central', address='СБД')
        self.order = Order.objects.create(
            order_number='AURA-T-1', user=self.customer, branch=branch, subtotal=9000, total_amount=9000)

    def client_for(self, user):
        client = APIClient()
        client.force_authenticate(user=user)
        return client

    def test_manager_sees_all_orders_with_customer(self):
        for user in (self.barista, self.boss):
            row = self.client_for(user).get('/api/orders/manage/').data['results'][0]
            self.assertEqual((row['customer_name'], row['customer_phone']), ('Ану', '99112233'))

    def test_others_cannot_manage(self):
        for user in (self.customer, self.staff_only):
            client = self.client_for(user)
            self.assertEqual(client.get('/api/orders/manage/').status_code, 403)
            res = client.post(f'/api/orders/{self.order.pk}/set-status/', {'status': 'ready'}, format='json')
            self.assertEqual(res.status_code, 403)
            self.assertEqual(client.patch(f'/api/orders/{self.order.pk}/', {'status': 'ready'}, format='json').status_code, 405)
        self.order.refresh_from_db()
        self.assertEqual(self.order.status, 'received')

    def test_manager_moves_status_forward_and_back(self):
        client = self.client_for(self.barista)
        for step in ('preparing', 'confirmed'):
            res = client.post(f'/api/orders/{self.order.pk}/set-status/', {'status': step}, format='json')
            self.assertEqual(res.data['status'], step)
        self.assertEqual(client.post(f'/api/orders/{self.order.pk}/set-status/', {'status': 'bogus'}, format='json').status_code, 400)

    def test_unpaid_order_cannot_be_moved(self):
        self.order.status = 'pending_payment'
        self.order.save()
        res = self.client_for(self.boss).post(f'/api/orders/{self.order.pk}/set-status/', {'status': 'ready'}, format='json')
        self.assertEqual(res.status_code, 400)

    def test_profile_flags_manager(self):
        self.assertTrue(self.client_for(self.barista).get('/api/profile/').data['can_manage_orders'])
        self.assertFalse(self.client_for(self.customer).get('/api/profile/').data['can_manage_orders'])

    def test_my_orders_stay_personal_for_managers(self):
        self.assertEqual(self.client_for(self.boss).get('/api/orders/').data['count'], 0)
