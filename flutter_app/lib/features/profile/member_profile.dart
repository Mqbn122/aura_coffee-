import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/network/api_client.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/widgets/favorite_heart_button.dart';
import '../../core/widgets/coffee_card.dart';
import '../../core/widgets/delivery_address_card.dart';
import '../admin/admin_orders_screen.dart';

enum _Page {
  profile,
  edit,
  favorites,
  addresses,
  addressForm,
  notices,
  password,
  help
}

class MemberProfile extends ConsumerStatefulWidget {
  const MemberProfile({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  ConsumerState<MemberProfile> createState() => _MemberState();
}

class _MemberState extends ConsumerState<MemberProfile> {
  _Page page = _Page.profile;
  Map<String, dynamic>? editingAddress;
  bool busy = false;
  String? error;
  final form = GlobalKey<FormState>();
  final values = <String, String>{};

  void open(_Page next) => setState(() {
        page = next;
        error = null;
        values.clear();
      });

  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted)
        setState(() => error =
            apiErrorMessage(e, 'Хадгалж чадсангүй. Дахин оролдоно уу.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(String key, String label,
          {String initial = '',
          bool optional = false,
          bool phone = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            key: ValueKey(key),
            initialValue: initial,
            enabled: !busy,
            keyboardType: phone ? TextInputType.phone : TextInputType.text,
            decoration: InputDecoration(labelText: label),
            validator: (raw) {
              final v = raw ?? '';
              if (!optional && v.trim().isEmpty)
                return 'Энэ талбарыг бөглөнө үү.';
              if (phone && canonicalizePhoneMn(v).length != 8)
                return '8 оронтой дугаар оруулна уу.';
              return null;
            },
            onSaved: (v) => values[key] = v!.trim(),
          ));

  Widget submit(String text, Future<void> Function() action) => FilledButton(
      onPressed: busy
          ? null
          : () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              act(action);
            },
      child: Text(text));

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final api = ref.read(apiClientProvider);
    final scope = ProviderScope.containerOf(context, listen: false);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? const Color(0xff241810) : AuraColors.lightSurface;
    final inset = dark ? const Color(0xff302219) : AuraColors.lightMuted;
    final accent = dark ? AuraColors.amberGold : AuraColors.warmRoast;
    final unread = user['welcome_read'] != true;
    String title;
    List<Widget> body;
    Widget tile(IconData icon, String label, VoidCallback action,
            {bool danger = false, String? badge}) =>
        ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: busy ? null : action,
            leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: inset, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon,
                    size: 18, color: danger ? Colors.redAccent : null)),
            title: Text(label,
                style: TextStyle(
                    fontSize: 15, color: danger ? Colors.redAccent : null)),
            trailing: danger
                ? null
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (badge != null)
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: accent.withValues(alpha: .13),
                              borderRadius: BorderRadius.circular(20)),
                          child: Text(badge,
                              style: TextStyle(fontSize: 11, color: accent))),
                    const Icon(Icons.chevron_right_rounded, size: 19),
                  ]));
    Widget box(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: inset, borderRadius: BorderRadius.circular(17)),
        child: child);
    Widget retry(VoidCallback action) => TextButton(
        onPressed: action,
        child: const Text('Ачаалж чадсангүй. Дахин оролдох'));
    void patchUser(dynamic data) {
      if (scope.read(userProfileProvider)?['id'] == user['id']) {
        scope.read(userProfileProvider.notifier).state =
            Map<String, dynamic>.from(data as Map);
      }
    }

    switch (page) {
      case _Page.profile:
        title = 'Профайл';
        final name = (user['full_name'] ?? '').toString().trim();
        body = [
          Center(
              child: Container(
                  width: 96,
                  height: 96,
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [
                        Color(0xff725132),
                        Color(0xffe9a353),
                        Color(0xff725132)
                      ])),
                  child: CircleAvatar(
                      backgroundColor: inset,
                      child: Text(
                          name.isEmpty
                              ? 'A'
                              : name.characters.first.toUpperCase(),
                          style: GoogleFonts.playfairDisplay(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color:
                                  Theme.of(context).colorScheme.onSurface))))),
          const SizedBox(height: 16),
          Text(name,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text("${user['phone']} · AURA Гишүүн", textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Center(
              child: FilledButton(
                  onPressed: () => open(_Page.edit),
                  child: const Text('Мэдээлэл засах'))),
          const Divider(height: 38),
          if (user['can_manage_orders'] == true)
            tile(Icons.admin_panel_settings_outlined, 'Захиалга удирдах (Админ)',
                () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AdminOrdersScreen()))),
          tile(Icons.shopping_bag_outlined, 'Миний захиалгууд',
              () => ref.read(navIndexProvider.notifier).state = 2),
          tile(Icons.favorite_border, 'Дуртай бүтээгдэхүүн',
              () => open(_Page.favorites)),
          tile(Icons.location_on_outlined, 'Хүргэлтийн хаягууд',
              () => open(_Page.addresses)),
          tile(
              Icons.notifications_none, 'Мэдэгдлүүд', () => open(_Page.notices),
              badge: unread ? '1 шинэ' : null),
          const Divider(height: 28),
          tile(Icons.lock_outline, 'Нууц үг & Аюулгүй байдал',
              () => open(_Page.password)),
          tile(Icons.help_outline, 'Тусламж', () => open(_Page.help)),
          tile(
              Icons.logout,
              'Гарах',
              () => act(() async {
                    await api.logout();
                    scope.read(cartProvider.notifier).clear();
                    scope.read(userProfileProvider.notifier).state = null;
                  }),
              danger: true),
        ];
      case _Page.edit:
        title = 'Мэдээлэл засах';
        body = [
          field('full_name', 'Нэр', initial: user['full_name'] ?? ''),
          field('phone', 'Утас', initial: user['phone'] ?? '', phone: true),
          submit('Хадгалах', () async {
            final response =
                await api.dio.patch('/api/profile/', data: Map.of(values));
            patchUser(response.data);
            if (mounted) open(_Page.profile);
          })
        ];
      case _Page.favorites:
        final saved = ref.watch(favoritesProvider);
        final catalog = ref.watch(dashboardHomeProvider);
        title = 'Дуртай бүтээгдэхүүн (${saved.valueOrNull?.length ?? 0})';
        final products = {
          for (final p in (catalog.valueOrNull?['products'] as List? ?? []))
            p['id']: p
        };
        body = [
          if (saved.hasError || catalog.hasError)
            retry(() {
              ref.invalidate(favoritesProvider);
              ref.invalidate(dashboardHomeProvider);
            })
          else if (!saved.hasValue || !catalog.hasValue)
            const LinearProgressIndicator()
          else if (saved.requireValue.isEmpty)
            box(const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Та дуртай бүтээгдэхүүн хадгалаагүй байна.',
                    textAlign: TextAlign.center)))
          else ...[
            GridView(
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: CoffeeCard.gridDelegate,
              children: [
                for (final id in saved.requireValue.keys)
                  if (products.containsKey(id))
                    CoffeeCard(key: ValueKey(id), product: products[id]),
              ],
            ),
            for (final id in saved.requireValue.keys)
              if (!products.containsKey(id))
                ListTile(
                  title: const Text('Борлуулалтад байхгүй бүтээгдэхүүн'),
                  trailing: FavoriteHeartButton(productId: id),
                ),
          ],
        ];
      case _Page.addresses:
        final rows = ref.watch(addressListProvider);
        title = 'Хүргэлтийн хаягууд (${rows.valueOrNull?.length ?? 0})';
        body = [
          if (rows.hasError)
            retry(() => ref.invalidate(addressListProvider))
          else if (!rows.hasValue)
            const LinearProgressIndicator()
          else if (rows.requireValue.isEmpty)
            box(const Text('Хадгалсан хаяг алга.', textAlign: TextAlign.center))
          else
            for (final row in rows.requireValue)
              DeliveryAddressCard(
                  address: row,
                  onEdit: () {
                    if (busy) return;
                    editingAddress = row;
                    open(_Page.addressForm);
                  },
                  onDelete: () async {
                    if (busy) return;
                    final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                                title: const Text('Хаяг устгах уу?'),
                                content: Text(
                                    '“${row['label']}” хаягийг хадгалсан жагсаалтаас устгана.'),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialog, false),
                                      child: const Text('Цуцлах')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(dialog, true),
                                      child: const Text('Устгах'))
                                ]));
                    if (!mounted || confirmed != true) return;
                    await act(() async {
                      await api.dio.delete('/api/addresses/${row['id']}/');
                      scope.invalidate(addressListProvider);
                    });
                  }),
          const SizedBox(height: 10),
          FilledButton.icon(
              onPressed: busy
                  ? null
                  : () {
                      editingAddress = null;
                      open(_Page.addressForm);
                    },
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Шинэ хаяг нэмэх')),
        ];
      case _Page.addressForm:
        final saved = editingAddress;
        title =
            saved == null ? 'Шинэ хүргэлтийн хаяг' : 'Хүргэлтийн хаяг засах';
        body = [
          field('label', 'Хаягийн нэр (Гэр, Оффис)',
              initial: saved?['label'] ?? ''),
          field('address', 'Дүүрэг, хороо, байр, тоот',
              initial: saved?['address'] ?? ''),
          field('phone', 'Утас',
              initial: saved?['phone'] ?? user['phone'] ?? '', phone: true),
          field('instructions', 'Орцны код эсвэл тайлбар',
              initial: saved?['instructions'] ?? '', optional: true),
          submit('Хадгалах', () async {
            if (saved == null) {
              await api.dio.post('/api/addresses/', data: Map.of(values));
            } else {
              await api.dio.patch('/api/addresses/${saved['id']}/',
                  data: Map.of(values));
            }
            scope.invalidate(addressListProvider);
            if (mounted) open(_Page.addresses);
          }),
        ];
      case _Page.notices:
        title = 'Мэдэгдлүүд (1)';
        body = [
          if (unread)
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: busy
                        ? null
                        : () => act(() async {
                              final response = await api.dio.patch(
                                  '/api/profile/',
                                  data: {'welcome_read': true});
                              patchUser(response.data);
                            }),
                    child: const Text('Бүгдийг уншсан болгох'))),
          box(const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Тавтай морил!',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 5),
                Text('AURA COFFEE-д амжилттай бүртгүүллээ.')
              ]))
        ];
      case _Page.password:
        title = 'Нууц үг & Аюулгүй байдал';
        body = [box(const Text('Нууц үгээ бусадтай бүү хуваалцаарай.'))];
      case _Page.help:
        title = 'Тусламж';
        body = const [
          ExpansionTile(title: Text('Захиалгаа хэрхэн шалгах вэ?'), children: [
            ListTile(
                title: Text(
                    '“Миний захиалгууд” хэсгээс захиалгын явц, нийт дүнгээ харна уу.'))
          ]),
          ExpansionTile(title: Text('Кофе хэрхэн хадгалах вэ?'), children: [
            ListTile(
                title: Text(
                    'Цэс дэх зүрхийг дараарай. Хадгалсан кофенууд “Дуртай бүтээгдэхүүн” хэсэгт харагдана.'))
          ]),
        ];
    }
    return ListView(
        key: ValueKey(page),
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 156),
        children: [
          Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: surface,
                  border: Border.all(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: .28)),
                  borderRadius: BorderRadius.circular(28)),
              child: Form(
                  key: form,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          IconButton.filledTonal(
                              tooltip: 'Буцах',
                              onPressed: busy
                                  ? null
                                  : () {
                                      if (page == _Page.profile) {
                                        ref
                                            .read(navIndexProvider.notifier)
                                            .state = 0;
                                      } else {
                                        open(page == _Page.addressForm
                                            ? _Page.addresses
                                            : _Page.profile);
                                      }
                                    },
                              icon: const Icon(Icons.arrow_back, size: 19)),
                          Expanded(
                              child: Text(title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold))),
                          const SizedBox(width: 32)
                        ]),
                        const SizedBox(height: 22),
                        ...body,
                        if (error != null)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(error!,
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error))),
                      ])))
        ]);
  }
}
