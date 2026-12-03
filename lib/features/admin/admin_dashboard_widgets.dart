import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/widgets.dart';

@immutable
class AdminRoleCount {
  const AdminRoleCount(this.role, this.count, this.color);

  final String role;
  final int count;
  final Color color;
}

List<AdminRoleCount> buildAdminRoleDistribution(
  Map<String, dynamic> statistics,
) {
  int count(String key) {
    final value = statistics[key];
    if (value is int && value >= 0) return value;
    if (value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.roundToDouble()) {
      return value.toInt();
    }
    throw FormatException(
        'Admin statistics did not contain a valid $key count.');
  }

  final total = count('users');
  final patients = count('patients');
  final doctors = count('doctors');
  final ashaWorkers = count('asha_workers');
  final admins = total - patients - doctors - ashaWorkers;
  if (admins < 0) {
    throw const FormatException(
      'Admin statistics role counts exceed the total user count.',
    );
  }
  return [
    AdminRoleCount('Admin', admins, AppColors.teal),
    AdminRoleCount('Doctor', doctors, AppColors.sage),
    AdminRoleCount('ASHA', ashaWorkers, AppColors.maroon),
    AdminRoleCount('Patient', patients, AppColors.muted),
  ];
}

class AdminQuickCreate extends StatelessWidget {
  const AdminQuickCreate({
    required this.busyKind,
    required this.onCreateAdmin,
    required this.onCreateAsha,
    required this.onCreateDoctor,
    super.key,
  });

  final String? busyKind;
  final VoidCallback onCreateAdmin;
  final VoidCallback onCreateAsha;
  final VoidCallback onCreateDoctor;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760
                  ? 3
                  : constraints.maxWidth >= 500
                      ? 2
                      : 1;
              const spacing = 16.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              final actions = [
                (
                  kind: 'admin',
                  title: 'Create Admin',
                  subtitle: 'Add an administrator',
                  icon: Icons.admin_panel_settings_outlined,
                  action: onCreateAdmin,
                ),
                (
                  kind: 'asha',
                  title: 'Create ASHA Worker',
                  subtitle: 'Add a community health worker',
                  icon: Icons.volunteer_activism_outlined,
                  action: onCreateAsha,
                ),
                (
                  kind: 'doctor',
                  title: 'Create Doctor',
                  subtitle: 'Add a clinician',
                  icon: Icons.medical_services_outlined,
                  action: onCreateDoctor,
                ),
              ];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick Create',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Create a secure account for your care team.',
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final item in actions)
                        SizedBox(
                          width: cardWidth,
                          height: 88,
                          child: _AdminQuickCreateCard(
                            key: ValueKey('admin-quick-create-${item.kind}'),
                            title: item.title,
                            subtitle: item.subtitle,
                            icon: item.icon,
                            busy: busyKind == item.kind,
                            enabled: busyKind == null,
                            onTap: item.action,
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      );
}

class _AdminQuickCreateCard extends StatelessWidget {
  const _AdminQuickCreateCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.busy,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: enabled ? onTap : null,
          hoverColor: AppColors.mutedSurface,
          focusColor: AppColors.mint,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x060D2438),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.mutedSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: AppColors.tealDark, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        busy ? 'Creating account…' : subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.mint,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.teal,
                          ),
                        )
                      : const Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.tealDark,
                          size: 20,
                        ),
                ),
              ],
            ),
          ),
        ),
      );
}

class AdminOverviewMetricCard extends StatelessWidget {
  const AdminOverviewMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.onTap,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: AppColors.mutedSurface,
          focusColor: AppColors.mint,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.mutedSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 24,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.arrow_outward_rounded,
                    color: accentColor.withValues(alpha: 0.72),
                    size: 16,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

class AdminUserDistributionChart extends StatelessWidget {
  const AdminUserDistributionChart({
    required this.roles,
    super.key,
  });

  final List<AdminRoleCount> roles;

  @override
  Widget build(BuildContext context) {
    final total = roles.fold<int>(0, (sum, role) => sum + role.count);
    Widget legendRow(AdminRoleCount role) {
      final share = total == 0 ? 0 : (role.count * 100 / total).round();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: role.color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                role.role,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 13,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${role.count}',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$share%',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'User distribution',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final chart = _DonutChart(roles: roles, total: total);
                final legend = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final role in roles) legendRow(role)],
                );
                if (constraints.maxWidth < 440) {
                  return Column(
                    children: [
                      chart,
                      const SizedBox(height: 12),
                      legend,
                    ],
                  );
                }
                return Row(
                  children: [
                    chart,
                    const SizedBox(width: 24),
                    Expanded(child: legend),
                  ],
                );
              },
            ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Admin count is derived from total users minus patient, doctor, and ASHA counts.',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@immutable
class AdminAccountOption {
  const AdminAccountOption({
    required this.id,
    required this.name,
    required this.reference,
  });

  final String id;
  final String name;
  final String reference;

  String get label => reference.isEmpty ? name : '$name · $reference';
}

class AdminAccountAutocomplete extends StatelessWidget {
  const AdminAccountAutocomplete({
    required this.options,
    required this.label,
    required this.onSelected,
    super.key,
  });

  final List<AdminAccountOption> options;
  final String label;
  final ValueChanged<AdminAccountOption?> onSelected;

  @override
  Widget build(BuildContext context) => FormField<AdminAccountOption>(
        validator: (value) => value == null ? 'Select $label.' : null,
        builder: (field) => Autocomplete<AdminAccountOption>(
          displayStringForOption: (option) => option.label,
          optionsBuilder: (value) {
            final query = value.text.trim().toLowerCase();
            if (query.isEmpty) return options.take(40);
            return options
                .where((option) => option.label.toLowerCase().contains(query))
                .take(40);
          },
          onSelected: (option) {
            field.didChange(option);
            onSelected(option);
          },
          fieldViewBuilder: (
            context,
            controller,
            focusNode,
            onFieldSubmitted,
          ) =>
              TextFormField(
            controller: controller,
            focusNode: focusNode,
            onChanged: (_) {
              field.didChange(null);
              onSelected(null);
            },
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: const Icon(Icons.search_rounded),
              errorText: field.errorText,
            ),
          ),
          optionsViewBuilder: (context, onSelected, matches) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: 240,
                  maxWidth: 420,
                ),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: matches.length,
                  itemBuilder: (context, index) {
                    final option = matches.elementAt(index);
                    return ListTile(
                      dense: true,
                      title: Text(option.name),
                      subtitle: Text(option.reference),
                      onTap: () => onSelected(option),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({required this.roles, required this.total});

  final List<AdminRoleCount> roles;
  final int total;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 152,
        height: 152,
        child: Semantics(
          label: 'User distribution, $total accounts',
          child: CustomPaint(
            painter: _DonutPainter(roles: roles, total: total),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total',
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'accounts',
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.roles, required this.total});

  final List<AdminRoleCount> roles;
  final int total;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    const strokeWidth = 17.0;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final background = Paint()
      ..color = AppColors.mutedSurface
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, background);
    if (total == 0) return;

    var startAngle = -math.pi / 2;
    for (final role in roles) {
      if (role.count == 0) continue;
      final sweep = role.count / total * math.pi * 2;
      final paint = Paint()
        ..color = role.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        bounds,
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.total != total ||
      oldDelegate.roles.length != roles.length ||
      !List.generate(
        roles.length,
        (index) =>
            oldDelegate.roles[index].count == roles[index].count &&
            oldDelegate.roles[index].color == roles[index].color,
      ).every((same) => same);
}

class AdminUsersTable extends StatelessWidget {
  const AdminUsersTable({
    required this.users,
    required this.currentUserId,
    required this.busyUserIds,
    required this.onView,
    required this.onEdit,
    required this.onToggleStatus,
    required this.onRegenerateActivation,
    super.key,
  });

  final List<Map<String, dynamic>> users;
  final String currentUserId;
  final Set<String> busyUserIds;
  final ValueChanged<Map<String, dynamic>> onView;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>> onToggleStatus;
  final ValueChanged<Map<String, dynamic>> onRegenerateActivation;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                horizontalMargin: 16,
                columnSpacing: 24,
                headingRowHeight: 44,
                dataRowMinHeight: 52,
                dataRowMaxHeight: 56,
                dividerThickness: 1,
                headingRowColor:
                    const WidgetStatePropertyAll(AppColors.mutedSurface),
                headingTextStyle: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                dataTextStyle: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                ),
                columns: const [
                  DataColumn(label: Text('Name')),
                  DataColumn(label: Text('Phone')),
                  DataColumn(label: Text('Role')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Created on')),
                  DataColumn(label: Text('Actions')),
                ],
                rows: users.map((user) {
                  final active = user['is_active'] == true;
                  final isSelf = user['id']?.toString() == currentUserId;
                  final userId = user['id']?.toString() ?? '';
                  final isBusy = busyUserIds.contains(userId);
                  final status = !active
                      ? 'Inactive'
                      : user['activation_complete'] == false
                          ? (user['activation_status']?.toString() ??
                              'Pending activation')
                          : 'Active';
                  final createdAt = DateTime.tryParse(
                    user['created_at']?.toString() ?? '',
                  );
                  return DataRow(
                    color: WidgetStateProperty.resolveWith((states) {
                      if (states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.focused)) {
                        return AppColors.mutedSurface;
                      }
                      return null;
                    }),
                    cells: [
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 200),
                          child: Text(
                            user['full_name']?.toString() ?? 'Account holder',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(Text(user['phone']?.toString() ?? '—')),
                      DataCell(
                          StatusPill(user['role']?.toString() ?? 'Unknown')),
                      DataCell(StatusPill(status)),
                      DataCell(
                        Text(
                          createdAt == null
                              ? 'Unavailable'
                              : '${createdAt.toLocal().day.toString().padLeft(2, '0')}/'
                                  '${createdAt.toLocal().month.toString().padLeft(2, '0')}/'
                                  '${createdAt.toLocal().year}',
                        ),
                      ),
                      DataCell(
                        PopupMenuButton<String>(
                          enabled: !isBusy,
                          tooltip:
                              'Actions for ${user['full_name'] ?? 'account'}',
                          padding: const EdgeInsets.all(12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: AppColors.border),
                          ),
                          color: AppColors.surface,
                          elevation: 3,
                          surfaceTintColor: Colors.transparent,
                          menuPadding: const EdgeInsets.symmetric(vertical: 4),
                          icon: isBusy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.teal,
                                  ),
                                )
                              : const Icon(Icons.more_horiz_rounded),
                          iconSize: 22,
                          onSelected: (action) {
                            switch (action) {
                              case 'view':
                                onView(user);
                                break;
                              case 'edit':
                                onEdit(user);
                                break;
                              case 'toggle':
                                onToggleStatus(user);
                                break;
                              case 'activation':
                                onRegenerateActivation(user);
                                break;
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: 'view',
                              child: Text('View details'),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit profile'),
                            ),
                            if (!isSelf || !active)
                              PopupMenuItem(
                                value: 'toggle',
                                child: Text(
                                  active
                                      ? 'Deactivate account'
                                      : 'Activate account',
                                  style: active
                                      ? const TextStyle(
                                          color: AppColors.danger,
                                        )
                                      : null,
                                ),
                              ),
                            if (user['activation_complete'] == false)
                              const PopupMenuItem(
                                value: 'activation',
                                child: Text('Regenerate activation token'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      );
}

class AdminAuditTable extends StatelessWidget {
  const AdminAuditTable({required this.logs, super.key});

  final List<Map<String, dynamic>> logs;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            horizontalMargin: 16,
            columnSpacing: 24,
            headingRowHeight: 44,
            dataRowMinHeight: 52,
            dataRowMaxHeight: 56,
            dividerThickness: 1,
            headingRowColor:
                const WidgetStatePropertyAll(AppColors.mutedSurface),
            headingTextStyle: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            dataTextStyle: const TextStyle(
              color: AppColors.ink,
              fontSize: 13,
            ),
            columns: const [
              DataColumn(label: Text('Time')),
              DataColumn(label: Text('Action')),
              DataColumn(label: Text('User')),
              DataColumn(label: Text('Details')),
            ],
            rows: logs.map((log) {
              final createdAt = DateTime.tryParse(
                log['created_at']?.toString() ?? '',
              );
              final actor = [
                log['actor_name']?.toString(),
                log['actor_role']?.toString(),
              ].where((value) => value != null && value.isNotEmpty).join(' · ');
              final details = [
                if (log['resource_type'] != null)
                  log['resource_type'].toString().replaceAll('_', ' '),
                if (log['resource_id'] != null) 'ID: ${log['resource_id']}',
              ].join(' · ');
              final action = (log['action']?.toString() ?? 'Audit event')
                  .toLowerCase()
                  .split('_')
                  .map((word) => word.isEmpty
                      ? word
                      : '${word[0].toUpperCase()}${word.substring(1)}')
                  .join(' ');
              return DataRow(
                color: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.hovered) ||
                      states.contains(WidgetState.focused)) {
                    return AppColors.mutedSurface;
                  }
                  return null;
                }),
                cells: [
                  DataCell(
                    Text(
                      createdAt == null
                          ? 'Unavailable'
                          : '${createdAt.toLocal().day.toString().padLeft(2, '0')}/'
                              '${createdAt.toLocal().month.toString().padLeft(2, '0')}/'
                              '${createdAt.toLocal().year} · '
                              '${createdAt.toLocal().hour.toString().padLeft(2, '0')}:'
                              '${createdAt.toLocal().minute.toString().padLeft(2, '0')}',
                    ),
                  ),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.mutedSurface,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        action,
                        style: const TextStyle(
                          color: AppColors.tealDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    Text(actor.isEmpty ? 'System / unknown' : actor),
                  ),
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: Text(
                        details.isEmpty ? 'No details recorded' : details,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      );
}
