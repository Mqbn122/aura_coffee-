import 'package:aura_coffee/core/network/api_client.dart';
import 'package:aura_coffee/core/state/aura_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class TestCatalogClient extends AuraApiClient {
  int price = 8000;

  @override
  Future<Map<String, dynamic>> fetchDashboardHome() async => {
        'products': [
          {'name': 'Latte', 'base_price': price}
        ],
      };
}

void main() {
  testWidgets('Catalog refresh picks up an edited product price',
      (tester) async {
    final api = TestCatalogClient();
    final scope = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api),
    ]);
    final subscription = scope.listen(dashboardHomeProvider, (_, __) {});
    await tester.pump();
    expect(subscription.read().requireValue['products'][0]['base_price'], 8000);
    api.price = 9500;
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(subscription.read().requireValue['products'][0]['base_price'], 9500);
    scope.dispose();
  });
}
