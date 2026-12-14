import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/network/api_client.dart';
import '../../core/state/aura_providers.dart';
import '../../core/theme/aura_theme.dart';
import '../../core/widgets/auth_coffee_bear.dart';
import 'member_profile.dart';

/// Phone-only Auth & Profile Screen with:
/// - Interactive Barista Coffee Bear Mascot (tracks Name/Phone, covers eyes on Password, peeks on Show Password)
/// - 3D Flip Animation (Matrix4.rotationY) when switching between Login & Register
/// - Clean Profile view (NO duplicate theme toggle inside Profile, NO Points/Demo/Admin)
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isRegister = false;
  bool _showPassword = false;
  bool _loading = false;
  String? _error;

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passFocus = FocusNode();
  final _confirmFocus = FocusNode();

  BearFocusField _bearFocus = BearFocusField.none;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_syncFocus);
    _phoneFocus.addListener(_syncFocus);
    _passFocus.addListener(_syncFocus);
    _confirmFocus.addListener(_syncFocus);
  }

  void _syncFocus() {
    setState(() {
      if (_passFocus.hasFocus) {
        _bearFocus = BearFocusField.password;
      } else if (_confirmFocus.hasFocus) {
        _bearFocus = BearFocusField.confirm;
      } else if (_nameFocus.hasFocus) {
        _bearFocus = BearFocusField.name;
      } else if (_phoneFocus.hasFocus) {
        _bearFocus = BearFocusField.phone;
      } else {
        _bearFocus = BearFocusField.none;
      }
    });
  }

  int get _activeTextLen {
    if (_bearFocus == BearFocusField.name) return _nameCtrl.text.length;
    if (_bearFocus == BearFocusField.phone) return _phoneCtrl.text.length;
    if (_bearFocus == BearFocusField.confirm) return _confirmCtrl.text.length;
    return _passCtrl.text.length;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _passFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final phone = canonicalizePhoneMn(_phoneCtrl.text);
    final pass = _passCtrl.text;
    final name = _nameCtrl.text.trim();

    if (_isRegister && name.isEmpty) {
      setState(() => _error = 'Нэрээ оруулна уу (жишээ: Балдан).');
      return;
    }
    if (phone.length < 8) {
      setState(() => _error = 'Зөв утасны дугаар оруулна уу (8 орон).');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = 'Нууц үг хамгийн багадаа 6 тэмдэгттэй байна.');
      return;
    }
    if (_isRegister && pass != _confirmCtrl.text) {
      setState(() => _error = 'Нууц үг таарахгүй байна. Дахин шалгана уу.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = ref.read(apiClientProvider);
      final user = _isRegister
          ? await api.registerWithPhone(fullName: name, phone: phone, password: pass)
          : await api.loginWithPhone(phone, pass);
      if (!mounted) return;
      _passCtrl.clear();
      _confirmCtrl.clear();
      _isRegister = false;
      ref.read(userProfileProvider.notifier).state = user;
    } catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(e, 'Нэвтрэх мэдээллийг хадгалж чадсангүй.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProfileProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AuraColors.lightInk : AuraColors.darkInk;
    final muted = isDark ? AuraColors.warmMutedText : AuraColors.mutedLightText;
    final surface = isDark ? AuraColors.darkSurface : AuraColors.lightSurface;

    if (user != null) return MemberProfile(key: ValueKey(user['id']), user: user);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 140),
      children: [
        // Interactive Barista Coffee Bear Mascot
        AuthCoffeeBear(
          focusedField: _bearFocus,
          textLength: _activeTextLen,
          showPassword: _showPassword,
          hasError: _error != null,
        ),
        const SizedBox(height: 14),

        // 3D Flip AnimatedSwitcher between Login and Register Forms
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 520),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final rotate = Tween(begin: pi / 2, end: 0.0).animate(animation);
            return AnimatedBuilder(
              animation: rotate,
              child: child,
              builder: (context, childWidget) {
                final angle = rotate.value;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0014)
                    ..rotateY(angle),
                  child: Opacity(
                    opacity: animation.value.clamp(0.0, 1.0),
                    child: childWidget,
                  ),
                );
              },
            );
          },
          child: Container(
            key: ValueKey(_isRegister),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark
                    ? AuraColors.caramelAccent.withValues(alpha: 0.18)
                    : AuraColors.darkInk.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isRegister ? 'Шинэ бүртгэл үүсгэх' : 'Системд нэвтрэх',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isRegister
                      ? 'Утасны дугаараараа бүртгүүлж захиалгаа хянаарай.'
                      : 'Утасны дугаар болон нууц үгээрээ нэвтэрнэ үү.',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 18),

                if (_isRegister) ...[
                  TextField(
                    controller: _nameCtrl,
                    focusNode: _nameFocus,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Нэр',
                      hintText: 'Балдан',
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                TextField(
                  controller: _phoneCtrl,
                  focusNode: _phoneFocus,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Утасны дугаар',
                    hintText: '99112233',
                    prefixIcon: Icon(Icons.phone_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: _passCtrl,
                  focusNode: _passFocus,
                  obscureText: !_showPassword,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Нууц үг',
                    hintText: '••••••••',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                      icon: Icon(
                        _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),

                if (_isRegister) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmCtrl,
                    focusNode: _confirmFocus,
                    obscureText: !_showPassword,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Нууц үг давтах',
                      hintText: '••••••••',
                      prefixIcon: Icon(Icons.lock_reset_rounded, size: 18),
                    ),
                  ),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],

                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _loading ? null : _submitAuth,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AuraColors.amberGold,
                    foregroundColor: AuraColors.darkCanvas,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _isRegister ? 'Бүртгүүлэх' : 'Нэвтрэх',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                        ),
                ),

                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() {
                    _isRegister = !_isRegister;
                    _confirmCtrl.clear();
                    _error = null;
                  }),
                  child: Text(
                    _isRegister
                        ? 'Бүртгэлтэй юу? Нэвтрэх →'
                        : 'Шинэ хэрэглэгч үү? Бүртгүүлэх →',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? AuraColors.caramelAccent : AuraColors.warmRoast,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
