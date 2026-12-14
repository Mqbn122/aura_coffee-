import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../motion/aura_motion.dart';
import '../network/api_client.dart';
import '../state/aura_providers.dart';
import '../theme/aura_theme.dart';
import 'star_rating.dart';

/// Stars, the member's own review and everyone else's, under a product.
/// Anyone can read; writing needs an account.
class ProductReviews extends ConsumerStatefulWidget {
  const ProductReviews({
    super.key,
    required this.productId,
    required this.onSignIn,
  });

  final int productId;
  final VoidCallback onSignIn;

  @override
  ConsumerState<ProductReviews> createState() => _ProductReviewsState();
}

class _ProductReviewsState extends ConsumerState<ProductReviews>
    with AutomaticKeepAliveClientMixin {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _editing = false;
  bool _busy = false;
  String? _formError;

  final _rows = <Map<String, dynamic>>[];
  int _page = 0;
  bool _more = true;
  bool _loading = false;
  String? _listError;

  /// Bumped on every reload, so a slow older answer is ignored.
  int _load = 0;

  /// Scrolling away must not lose a half-written review.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool reset = false}) async {
    if (_loading && !reset) return;
    final load = reset ? ++_load : _load;
    final page = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _listError = null;
    });
    try {
      final (rows, more) = await ref
          .read(apiClientProvider)
          .fetchReviews(widget.productId, page);
      if (!mounted || load != _load) return;
      setState(() {
        if (reset) _rows.clear();
        // A review added meanwhile shifts pages; never show one twice.
        final known = {for (final r in _rows) r['id']};
        _rows.addAll(rows.where((r) => !known.contains(r['id'])));
        _page = page;
        _more = more;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || load != _load) return;
      setState(() {
        _loading = false;
        _listError = apiErrorMessage(e, 'Сэтгэгдлүүдийг ачаалж чадсангүй.');
      });
    }
  }

  /// Reloads everything the change affects, including stars in the menu.
  void _refresh() {
    ref.invalidate(reviewSummaryProvider(widget.productId));
    ref.invalidate(dashboardHomeProvider);
    _fetch(reset: true);
  }

  Future<void> _save() async {
    if (_stars == 0) {
      setState(() => _formError = 'Одоор үнэлнэ үү.');
      return;
    }
    await _run(
      () => ref
          .read(apiClientProvider)
          .saveReview(widget.productId, _stars, _comment.text.trim()),
      'Сэтгэгдлийг хадгалж чадсангүй. Дахин оролдоно уу.',
    );
  }

  Future<void> _delete(int id) => _run(
        () => ref.read(apiClientProvider).deleteReview(id),
        'Сэтгэгдлийг устгаж чадсангүй. Дахин оролдоно уу.',
        clear: true,
      );

  Future<void> _run(Future<void> Function() action, String failure,
      {bool clear = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      await action();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      setState(() {
        _editing = false;
        if (clear) {
          _stars = 0;
          _comment.clear();
        }
      });
      _refresh();
    } catch (e) {
      if (mounted) setState(() => _formError = apiErrorMessage(e, failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(int id) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Сэтгэгдлээ устгах уу?'),
        content: const Text('Таны од болон сэтгэгдэл бүрмөсөн устана.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Болих'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Устгах'),
          ),
        ],
      ),
    );
    if (yes == true) await _delete(id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final summary = ref.watch(reviewSummaryProvider(widget.productId));
    final signedIn = ref.watch(userProfileProvider.select((u) => u != null));
    final data = summary.valueOrNull;
    final mine = data?['mine'] as Map?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
            height: 56,
            color: AuraColors.caramelAccent.withValues(alpha: 0.18)),
        Text(
          'Сэтгэгдэл ба үнэлгээ',
          style: GoogleFonts.playfairDisplay(
              fontSize: 24, fontWeight: FontWeight.w600, color: ink),
        ),
        const SizedBox(height: 16),
        if (data != null)
          _Summary(data: data, ink: ink, muted: muted)
        else if (summary.hasError)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(reviewSummaryProvider(widget.productId)),
              child: const Text('Үнэлгээг дахин ачаалах'),
            ),
          )
        else
          AuraShimmer(
              child: AuraShimmer.block(context, height: 132, radius: 24)),
        const SizedBox(height: 18),
        if (!signedIn)
          _SignInNote(onSignIn: widget.onSignIn, ink: ink, muted: muted)
        else if (data != null)
          SmoothHeight(
            child: mine != null && !_editing
                ? _mineCard(mine, ink, muted)
                : _form(mine, ink, muted),
          ),
        const SizedBox(height: 22),
        ..._list(ink, muted),
      ],
    );
  }

  Widget _form(Map? mine, Color ink, Color muted) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mine == null ? 'Та хэдэн од өгөх вэ?' : 'Сэтгэгдлээ засах',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: ink),
          ),
          const SizedBox(height: 6),
          StarPicker(
            value: _stars,
            onChanged: _busy
                ? null
                : (v) => setState(() {
                      _stars = v;
                      _formError = null;
                    }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _comment,
            enabled: !_busy,
            minLines: 2,
            maxLines: 6,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'Амт, үнэр, сэтгэгдлээ хуваалцаарай…',
            ),
          ),
          if (_formError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_formError!,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600)),
            ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton(
                onPressed: _busy ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AuraColors.amberGold,
                  foregroundColor: AuraColors.darkCanvas,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                  shape: const StadiumBorder(),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(mine == null ? 'Сэтгэгдэл үлдээх' : 'Хадгалах',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              if (mine != null)
                TextButton(
                  onPressed:
                      _busy ? null : () => setState(() => _editing = false),
                  child: const Text('Болих'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mineCard(Map mine, Color ink, Color muted) {
    return _Panel(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Таны сэтгэгдэл',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
              ),
              StarRow(value: (mine['rating'] as num).toDouble(), size: 20),
            ],
          ),
          if ((mine['comment'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(mine['comment'].toString(),
                style: TextStyle(fontSize: 14, height: 1.5, color: ink)),
          ],
          if (_formError != null) ...[
            const SizedBox(height: 8),
            Text(_formError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 6),
          Wrap(
            children: [
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _stars = (mine['rating'] as num).toInt();
                          _comment.text = (mine['comment'] ?? '').toString();
                          _formError = null;
                          _editing = true;
                        }),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Засах'),
              ),
              TextButton.icon(
                onPressed:
                    _busy ? null : () => _confirmDelete(mine['id'] as int),
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Устгах'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _list(Color ink, Color muted) {
    final others = [
      for (final r in _rows)
        if (r['is_mine'] != true) r
    ];
    return [
      for (final row in others)
        Presence(
          key: ValueKey('review-${row['id']}'),
          present: true,
          onGone: () {},
          child: _ReviewTile(row: row, ink: ink, muted: muted),
        ),
      if (_listError != null)
        Column(children: [
          Text(_listError!, style: TextStyle(color: muted)),
          TextButton(
              onPressed: () => _fetch(reset: _page == 0),
              child: const Text('Дахин оролдох')),
        ])
      else if (_loading)
        AuraShimmer(child: AuraShimmer.block(context, height: 92, radius: 22))
      else if (_more)
        TextButton(onPressed: _fetch, child: const Text('Цааш нь үзэх'))
      else if (others.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            _rows.isEmpty
                ? 'Анхны сэтгэгдлийг та үлдээгээрэй.'
                : 'Бусад хүн одоогоор сэтгэгдэл бичээгүй байна.',
            style: TextStyle(color: muted, fontSize: 13.5),
          ),
        ),
    ];
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.highlight = false});

  final Widget child;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AuraColors.darkSurface : AuraColors.lightSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: highlight
              ? AuraColors.amberGold.withValues(alpha: 0.55)
              : AuraColors.caramelAccent.withValues(alpha: 0.18),
        ),
      ),
      // Buttons and fields draw their ink on this, not under the colour.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.data, required this.ink, required this.muted});

  final Map<String, dynamic> data;
  final Color ink, muted;

  @override
  Widget build(BuildContext context) {
    final average = (data['average'] as num?)?.toDouble();
    final count = (data['count'] as num).toInt();
    final stars = data['stars'] as Map;
    return _Panel(
      child: Row(
        children: [
          Column(
            children: [
              Text(
                average?.toStringAsFixed(1) ?? '–',
                style: GoogleFonts.playfairDisplay(
                    fontSize: 46,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    color: ink),
              ),
              const SizedBox(height: 4),
              StarRow(value: average ?? 0, size: 17),
              const SizedBox(height: 6),
              Text(count == 0 ? 'Сэтгэгдэлгүй' : '$count сэтгэгдэл',
                  style: TextStyle(fontSize: 12, color: muted)),
            ],
          ),
          const SizedBox(width: 22),
          Expanded(
            child: Column(
              children: [
                for (int n = 5; n >= 1; n--)
                  _Bar(
                    star: n,
                    total: (stars['$n'] as num).toInt(),
                    share: count == 0 ? 0 : (stars['$n'] as num) / count,
                    muted: muted,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.star,
    required this.total,
    required this.share,
    required this.muted,
  });

  final int star, total;
  final double share;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$star од: $total',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.5),
        child: Row(
          children: [
            SizedBox(
                width: 10,
                child: Text('$star',
                    style: TextStyle(fontSize: 11.5, color: muted))),
            const Icon(Icons.star_rounded,
                size: 12, color: AuraColors.amberGold),
            const SizedBox(width: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: share),
                  duration:
                      AuraMotion.of(context, const Duration(milliseconds: 900)),
                  curve: AuraMotion.enter,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 7,
                    color: AuraColors.amberGold,
                    backgroundColor:
                        AuraColors.amberGold.withValues(alpha: 0.16),
                  ),
                ),
              ),
            ),
            SizedBox(
                width: 28,
                child: Text('$total',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 11.5, color: muted))),
          ],
        ),
      ),
    );
  }
}

class _SignInNote extends StatelessWidget {
  const _SignInNote({
    required this.onSignIn,
    required this.ink,
    required this.muted,
  });

  final VoidCallback onSignIn;
  final Color ink, muted;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Та ч бас сэтгэгдлээ үлдээгээрэй',
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: ink),
          ),
          const SizedBox(height: 4),
          Text('Од өгч, сэтгэгдэл бичихэд нэвтэрсэн байх шаардлагатай.',
              style: TextStyle(fontSize: 13, color: muted)),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onSignIn,
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              side: const BorderSide(color: AuraColors.amberGold),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.login_rounded, size: 17),
            label: const Text('Нэвтрэх',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.row,
    required this.ink,
    required this.muted,
  });

  final Map<String, dynamic> row;
  final Color ink, muted;

  @override
  Widget build(BuildContext context) {
    final author = row['author'].toString();
    final comment = (row['comment'] ?? '').toString();
    final date = DateTime.tryParse(row['created_at'].toString())?.toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Panel(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: AuraColors.amberGold.withValues(alpha: 0.24),
              child: Text(author.characters.first.toUpperCase(),
                  style: TextStyle(fontWeight: FontWeight.w800, color: ink)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: ink)),
                      ),
                      if (date != null)
                        Text(DateFormat('yyyy.MM.dd').format(date),
                            style: TextStyle(fontSize: 11.5, color: muted)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StarRow(
                          value: (row['rating'] as num).toDouble(), size: 15),
                      if (row['verified'] == true)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.verified_rounded,
                                size: 13, color: AuraColors.amberGold),
                            const SizedBox(width: 3),
                            Text('Захиалж үзсэн',
                                style: TextStyle(fontSize: 11.5, color: muted)),
                          ],
                        ),
                    ],
                  ),
                  if (comment.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(comment,
                        style:
                            TextStyle(fontSize: 14, height: 1.5, color: ink)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
