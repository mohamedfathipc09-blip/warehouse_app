import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

const kLoginInk = Color(0xFF1D2A5E);
const kLoginMint = Color(0xFFBFE9E4);
const kLoginError = Color(0xFFFFB4AB);

/// Full-screen gradient used behind the login form (UI only).
class LoginBackground extends StatelessWidget {
  const LoginBackground({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D2A5E), Color(0xFF25557A), Color(0xFF3B8782)],
          stops: [0, 0.7, 1],
        ),
      ),
      child: child,
    );
  }
}

/// Light logo (transparent PNG, no frame) with a soft drop shadow and the
/// "WAREHOUSE PORTAL" caption under it.
class LogoHeader extends StatelessWidget {
  const LogoHeader({super.key});
  @override
  Widget build(BuildContext context) {
    const asset = 'assets/images/logo_light.png';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 36),
        SizedBox(
          width: 200,
          height: 218,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: const Offset(0, 8),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Image.asset(asset,
                      fit: BoxFit.contain,
                      color: const Color(0xFF0B1A4A).withValues(alpha: 0.35),
                      colorBlendMode: BlendMode.srcIn),
                ),
              ),
              Image.asset(asset, fit: BoxFit.contain),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('WAREHOUSE PORTAL',
            textDirection: TextDirection.ltr,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 4,
                color: Colors.white.withValues(alpha: 0.9))),
      ],
    );
  }
}

/// Label above a rounded translucent field with a focus halo.
class LoginField extends StatefulWidget {
  const LoginField({
    super.key,
    required this.label,
    required this.icon,
    required this.controller,
    this.hint,
    this.enabled = true,
    this.obscure = false,
    this.suffix,
    this.autofillHints,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.validator,
  });
  final String label;
  final String? hint;
  final IconData icon;
  final TextEditingController controller;
  final bool enabled;
  final bool obscure;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  @override
  State<LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<LoginField> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  OutlineInputBorder _border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: 1));

  @override
  Widget build(BuildContext context) {
    final white70 = Colors.white.withValues(alpha: 0.72);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: _focused
                ? [
                    BoxShadow(
                        color: Colors.white.withValues(alpha: 0.22),
                        spreadRadius: 3)
                  ]
                : const [],
          ),
          child: TextFormField(
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled,
            obscureText: widget.obscure,
            textDirection: TextDirection.ltr,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            onFieldSubmitted: widget.onSubmitted,
            validator: widget.validator,
            cursorColor: Colors.white,
            style: const TextStyle(fontSize: 15, color: Colors.white),
            decoration: InputDecoration(
              isDense: false,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.14),
              hintText: widget.hint,
              hintStyle: TextStyle(fontSize: 15, color: white70),
              errorStyle: const TextStyle(fontSize: 13, color: kLoginError),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              constraints: const BoxConstraints(minHeight: 52),
              prefixIcon: Icon(widget.icon, size: 20, color: white70),
              suffixIcon: widget.suffix,
              enabledBorder: _border(Colors.white.withValues(alpha: 0.35)),
              disabledBorder: _border(Colors.white.withValues(alpha: 0.35)),
              focusedBorder: _border(Colors.white),
              errorBorder: _border(kLoginError),
              focusedErrorBorder: _border(kLoginError),
            ),
          ),
        ),
      ],
    );
  }
}

/// White full-width button with loading and hover states.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
      {super.key, required this.label, required this.busy, required this.onPressed});
  final String label;
  final bool busy;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 8)),
        ],
      ),
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.hovered)
                  ? const Color(0xFFE6F4F2)
                  : Colors.white),
          foregroundColor: const WidgetStatePropertyAll(kLoginInk),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: kLoginInk))
            : Text(label,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: kLoginInk)),
      ),
    );
  }
}
