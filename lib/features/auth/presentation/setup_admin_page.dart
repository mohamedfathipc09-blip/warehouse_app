import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/username.dart';
import 'auth_providers.dart';
import 'widgets/login_widgets.dart';

/// Shown only on first run (no admin exists yet). Creates the first admin.
class SetupAdminPage extends ConsumerStatefulWidget {
  const SetupAdminPage({super.key});
  @override
  ConsumerState<SetupAdminPage> createState() => _SetupAdminPageState();
}

class _SetupAdminPageState extends ConsumerState<SetupAdminPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _user, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).createFirstAdmin(
          name: _name.text, username: _user.text, password: _pass.text);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const white72 = Color(0xE0FFFFFF);
    return Theme(
      data: AppTheme.approvedAuth(),
      child: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: LoginBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: LogoHeader()),
                        const SizedBox(height: 24),
                        const Text('إنشاء حساب المدير الأول',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                color: Colors.white)),
                        const SizedBox(height: 8),
                        const Text('أول مرة تشغل التطبيق. اعمل حساب المدير.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, color: white72)),
                        const SizedBox(height: 28),
                        LoginField(
                          label: 'الاسم',
                          icon: Icons.badge_outlined,
                          controller: _name,
                          enabled: !_busy,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'اكتب الاسم'
                              : null,
                        ),
                        const SizedBox(height: 20),
                        LoginField(
                          label: 'اسم المستخدم',
                          icon: Icons.person_outline,
                          controller: _user,
                          enabled: !_busy,
                          textInputAction: TextInputAction.next,
                          validator: validateUsername,
                        ),
                        const SizedBox(height: 20),
                        LoginField(
                          label: 'كلمة السر',
                          icon: Icons.lock_outline,
                          controller: _pass,
                          enabled: !_busy,
                          obscure: true,
                          textInputAction: TextInputAction.next,
                          validator: validatePassword,
                        ),
                        const SizedBox(height: 20),
                        LoginField(
                          label: 'تأكيد كلمة السر',
                          icon: Icons.lock_reset,
                          controller: _pass2,
                          enabled: !_busy,
                          obscure: true,
                          onSubmitted: (_) => _submit(),
                          validator: (v) =>
                              v != _pass.text ? 'كلمتين السر مش زي بعض' : null,
                        ),
                        const SizedBox(height: 20),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(_error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 13, color: kLoginError)),
                          ),
                        PrimaryButton(
                            label: 'إنشاء الحساب',
                            busy: _busy,
                            onPressed: _submit),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }
}
