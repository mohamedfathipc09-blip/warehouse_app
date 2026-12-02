import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/utils/username.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/states.dart';
import '../../auth/domain/app_user.dart';
import '../../audit/data/audit_repository.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inventory/presentation/inventory_providers.dart';

/// Admin: create technician accounts and manage trades / permissions.
class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider).value!;
    final users = ref.watch(usersProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editDialog(context, ref, null),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('حساب جديد'),
      ),
      body: asyncBody(users, (list) {
        if (list.length <= 1) {
          return MessageView(
            icon: Icons.group_outlined,
            title: 'مفيش حسابات لسه',
            message: 'ضيف حساب لكل فني أو أمين مخزن وحدد صلاحياته.',
            actionLabel: 'حساب جديد',
            onAction: () => _editDialog(context, ref, null),
          );
        }
        return PageBody(
          maxWidth: 800,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (c, i) => _UserCard(user: list[i], isMe: list[i].uid == me.uid),
          ),
        );
      },
          onRetry: () => ref.invalidate(usersProvider),
          loading: const SkeletonList(count: 5)),
    );
  }
}

/// Colored specialty chip (icon + label in a muted per-trade color).
class _TradeChip extends StatelessWidget {
  const _TradeChip(this.trade);
  final String trade;
  @override
  Widget build(BuildContext context) {
    final c = tradeColor(trade);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(tradeIcon(trade), size: 14, color: c),
        const SizedBox(width: 4),
        Text(kTrades[trade] ?? trade,
            style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Account status chip: نشط / موقوف.
class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.active});
  final bool active;
  @override
  Widget build(BuildContext context) {
    final c = active ? kColorOk : kColorOut;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(active ? 'نشط' : 'موقوف',
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Permission indicator: colored icon when granted, muted when not.
class _PermIcon extends StatelessWidget {
  const _PermIcon({required this.granted, required this.icon, required this.label});
  final bool granted;
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = granted
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;
    return Tooltip(
      message: '$label: ${granted ? 'مسموح' : 'مش مسموح'}',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(granted ? icon : Icons.block, size: 18, color: c),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 12,
                color: c,
                fontWeight: granted ? FontWeight.w700 : FontWeight.w400)),
      ]),
    );
  }
}

class _UserCard extends ConsumerWidget {
  const _UserCard({required this.user, required this.isMe});
  final AppUser user;
  final bool isMe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(accountsRepositoryProvider);
    Future<void> run(Future<void> Function() f, String ok) async {
      try {
        await f();
        if (context.mounted) showMsg(context, ok);
      } catch (e) {
        if (context.mounted) showMsg(context, '$e', error: true);
      }
    }

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text(user.name.isEmpty ? '?' : user.name[0])),
        title: Row(children: [
          Flexible(child: Text(user.name)),
          if (!user.isAdmin)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: _ActiveChip(active: user.active),
            ),
        ]),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: user.isAdmin
              ? Text('مدير  •  @${user.username}')
              : user.isStorekeeper
                  ? Text('أمين مخزن  •  @${user.username}')
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('@${user.username}'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in user.trades) _TradeChip(t),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    _PermIcon(
                        granted: user.canRemove,
                        icon: Icons.remove_circle_outline,
                        label: 'سحب'),
                    const SizedBox(width: 14),
                    _PermIcon(
                        granted: user.canAdd,
                        icon: Icons.add_circle_outline,
                        label: 'إضافة'),
                  ]),
                ]),
        ),
        trailing: user.isAdmin || isMe
            ? null
            : PopupMenuButton<String>(
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      _editDialog(context, ref, user);
                    case 'toggle':
                      await run(
                          () => repo.updateTechnician(user.uid,
                              name: user.name,
                              trades: user.trades,
                              canAdd: user.canAdd,
                              canRemove: user.canRemove,
                              active: !user.active),
                          user.active ? 'الحساب اتعطل.' : 'الحساب اتفعل.');
                      unawaited(ref.read(auditRepositoryProvider).log(
                          ref.read(currentUserProvider).value!,
                          action: user.active ? 'تعطيل حساب' : 'تفعيل حساب',
                          targetType: 'user',
                          targetName: user.name));
                    case 'password':
                      _passwordDialog(context, ref, user);
                    case 'delete':
                      final ok = await confirm(context,
                          title: 'حذف الحساب',
                          message: 'هيتحذف حساب ${user.name} ومش هيعرف يدخل تاني. سجل حركاته هيفضل محفوظ. متأكد؟',
                          action: 'حذف',
                          danger: true);
                      if (ok) await run(() => repo.deleteTechnician(user), 'الحساب اتحذف.');
                      if (ok) {
                        unawaited(ref.read(auditRepositoryProvider).log(
                            ref.read(currentUserProvider).value!,
                            action: 'حذف حساب',
                            targetType: 'user',
                            targetName: user.name));
                      }
                  }
                },
                itemBuilder: (c) => [
                  const PopupMenuItem(value: 'edit', child: Text('تعديل التخصص والصلاحيات')),
                  PopupMenuItem(value: 'toggle', child: Text(user.active ? 'تعطيل الحساب' : 'تفعيل الحساب')),
                  const PopupMenuItem(value: 'password', child: Text('تغيير كلمة السر')),
                  const PopupMenuItem(value: 'delete', child: Text('حذف الحساب')),
                ],
              ),
      ),
    );
  }
}

Future<void> _editDialog(BuildContext context, WidgetRef ref, AppUser? u) async {
  await showDialog(
    context: context,
    builder: (c) => _EditDialog(user: u),
  );
}

class _EditDialog extends ConsumerStatefulWidget {
  const _EditDialog({this.user});
  final AppUser? user;
  @override
  ConsumerState<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends ConsumerState<_EditDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user?.name ?? '');
  final _username = TextEditingController();
  final _password = TextEditingController();
  late final Set<String> _trades = {...?widget.user?.trades};
  late bool _canAdd = widget.user?.canAdd ?? false;
  late bool _canRemove = widget.user?.canRemove ?? true;
  late String _role = widget.user?.role ?? Roles.technician;
  bool get _isStorekeeper => _role == Roles.storekeeper;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!_isStorekeeper && _trades.isEmpty) {
      setState(() => _error = 'اختار تخصص واحد على الأقل.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(accountsRepositoryProvider);
      if (widget.user == null) {
        await repo.createTechnician(
            name: _name.text,
            username: _username.text,
            password: _password.text,
            trades: _isStorekeeper ? const [] : _trades.toList(),
            canAdd: _isStorekeeper ? true : _canAdd,
            canRemove: _isStorekeeper ? true : _canRemove,
            role: _role);
      } else {
        await repo.updateTechnician(widget.user!.uid,
            name: _name.text,
            trades: _trades.toList(),
            canAdd: _canAdd,
            canRemove: _canRemove,
            active: widget.user!.active);
        unawaited(ref.read(auditRepositoryProvider).log(
            ref.read(currentUserProvider).value!,
            action: 'تعديل بيانات وصلاحيات فني',
            targetType: 'user',
            targetName: _name.text.trim()));
      }
      if (mounted) {
        Navigator.pop(context);
        showMsg(context, widget.user == null ? 'تم إنشاء الحساب.' : 'تم الحفظ.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.user == null;
    return AlertDialog(
      title: Text(isNew
          ? (_isStorekeeper ? 'أمين مخزن جديد' : 'فني جديد')
          : 'تعديل ${widget.user!.name}'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'الاسم'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'اكتب الاسم' : null,
              ),
              if (isNew) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _username,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'اسم المستخدم (إنجليزي)'),
                  validator: validateUsername,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'كلمة السر'),
                  validator: validatePassword,
                ),
              ],
              if (isNew) ...[
                const SizedBox(height: 16),
                const Text('نوع الحساب'),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: Roles.technician,
                        label: Text('فني'),
                        icon: Icon(Icons.engineering_outlined)),
                    ButtonSegment(
                        value: Roles.storekeeper,
                        label: Text('أمين مخزن'),
                        icon: Icon(Icons.warehouse_outlined)),
                  ],
                  selected: {_role},
                  onSelectionChanged: (s) => setState(() => _role = s.first),
                ),
              ],
              if (_isStorekeeper) ...[
                const SizedBox(height: 12),
                Text(
                    'أمين المخزن بيشوف كل التخصصات، يضيف ويعدل الأصناف، ويسجل الحركات. مش بيدير الحسابات ولا الصلاحيات ولا يمسح أصناف.',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
              if (!_isStorekeeper) ...[
              const SizedBox(height: 16),
              const Text('التخصصات'),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final e in kTrades.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: _trades.contains(e.key),
                    onSelected: (s) => setState(() => s ? _trades.add(e.key) : _trades.remove(e.key)),
                    showCheckmark: true,
                    selectedColor: tradeColor(e.key).withValues(alpha: 0.15),
                    checkmarkColor: tradeColor(e.key),
                    labelStyle: TextStyle(
                        color: _trades.contains(e.key) ? tradeColor(e.key) : null,
                        fontWeight: _trades.contains(e.key) ? FontWeight.w700 : FontWeight.w400),
                    side: BorderSide(
                        color: _trades.contains(e.key)
                            ? tradeColor(e.key)
                            : Theme.of(context).colorScheme.outlineVariant),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('يقدر يضيف للمخزون'),
                value: _canAdd,
                onChanged: (v) => setState(() => _canAdd = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('يقدر يسحب من المخزون'),
                value: _canRemove,
                onChanged: (v) => setState(() => _canRemove = v),
              ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: const TextStyle(color: kColorOut)),
                ),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('حفظ'),
        ),
      ],
    );
  }
}

Future<void> _passwordDialog(BuildContext context, WidgetRef ref, AppUser u) async {
  final ctrl = TextEditingController();
  final form = GlobalKey<FormState>();
  var busy = false;
  String? error;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      return AlertDialog(
        title: Text('كلمة سر جديدة لـ ${u.name}'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: ctrl,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'كلمة السر الجديدة'),
              validator: validatePassword,
            ),
            if (error != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: kColorOut))),
          ]),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: busy
                ? null
                : () async {
                    if (!form.currentState!.validate()) return;
                    setState(() => busy = true);
                    try {
                      await ref.read(accountsRepositoryProvider).resetPassword(u, ctrl.text);
                      unawaited(ref.read(auditRepositoryProvider).log(
                          ref.read(currentUserProvider).value!,
                          action: 'تغيير كلمة سر فني',
                          targetType: 'user',
                          targetName: u.name));
                      if (c.mounted) Navigator.pop(c);
                      if (context.mounted) showMsg(context, 'كلمة السر اتغيرت.');
                    } catch (e) {
                      setState(() {
                        busy = false;
                        error = '$e';
                      });
                    }
                  },
            child: const Text('تغيير'),
          ),
        ],
      );
    }),
  );
  ctrl.dispose();
}
