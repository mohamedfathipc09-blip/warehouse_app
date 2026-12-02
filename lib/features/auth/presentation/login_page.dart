import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/username.dart';
import 'auth_providers.dart';
import 'widgets/login_widgets.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true;
  bool _remember = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(
              username: _user.text, password: _pass.text, remember: _remember);
      // Lets the browser / phone offer to save the login in its own
      // password manager (the app never stores the password itself).
      TextInput.finishAutofillContext(shouldSave: _remember);
      // Router redirects to /home when the user stream emits.
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _forgot() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تواصل مع مدير المستودع لإعادة تعيين كلمة السر')));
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
                    child: AutofillGroup(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: LogoHeader()),
                          const SizedBox(height: 24),
                          const Text('أهلاً بعودتك',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                          const SizedBox(height: 8),
                          const Text('سجّل دخولك لإدارة مستودع الشركة',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14, color: white72)),
                          const SizedBox(height: 28),
                          LoginField(
                            label: 'اسم المستخدم',
                            icon: Icons.person_outline,
                            controller: _user,
                            enabled: !_busy,
                            keyboardType: TextInputType.visiblePassword,
                            autofillHints: const [AutofillHints.username],
                            textInputAction: TextInputAction.next,
                            validator: validateUsername,
                          ),
                          const SizedBox(height: 20),
                          LoginField(
                            label: 'كلمة السر',
                            icon: Icons.lock_outline,
                            controller: _pass,
                            enabled: !_busy,
                            obscure: _hide,
                            autofillHints: const [AutofillHints.password],
                            onSubmitted: (_) => _submit(),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'اكتب كلمة السر'
                                : null,
                            suffix: IconButton(
                              tooltip: 'إظهار كلمة السر',
                              constraints: const BoxConstraints(
                                  minWidth: 44, minHeight: 44),
                              icon: Icon(
                                  _hide ? Icons.visibility : Icons.visibility_off,
                                  size: 20,
                                  color: white72),
                              onPressed: () => setState(() => _hide = !_hide),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              if (kIsWeb)
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: _busy
                                      ? null
                                      : () => setState(
                                          () => _remember = !_remember),
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: Checkbox(
                                            value: _remember,
                                            onChanged: _busy
                                                ? null
                                                : (v) => setState(
                                                    () => _remember = v ?? true),
                                            fillColor: WidgetStateProperty
                                                .resolveWith((s) => s.contains(
                                                        WidgetState.selected)
                                                    ? Colors.white
                                                    : Colors.transparent),
                                            checkColor: kLoginInk,
                                            side: const BorderSide(
                                                color: Colors.white, width: 1.5),
                                            materialTapTargetSize:
                                                MaterialTapTargetSize.shrinkWrap,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text('تذكرني',
                                            style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.white)),
                                      ],
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              TextButton(
                                onPressed: _busy ? null : _forgot,
                                style: TextButton.styleFrom(
                                    foregroundColor: kLoginMint,
                                    minimumSize: const Size(44, 44)),
                                child: const Text('نسيت كلمة السر؟',
                                    style: TextStyle(fontSize: 14)),
                              ),
                            ],
                          ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(_error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 13, color: kLoginError)),
                            ),
                          const SizedBox(height: 4),
                          PrimaryButton(
                              label: 'تسجيل الدخول',
                              busy: _busy,
                              onPressed: _submit),
                          const SizedBox(height: 18),
                          const Text('لا يوجد حساب؟ تواصل مع مدير المستودع',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: white72)),
                        ],
                      ),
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
