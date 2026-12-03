import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import '../domain/models.dart';

List<TextInputFormatter> tenDigitMobileInputFormatters() => [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(10),
    ];

String? validateTenDigitMobileNumber(String? value) =>
    RegExp(r'^[0-9]{10}$').hasMatch((value ?? '').trim())
        ? null
        : 'Enter a valid 10-digit mobile number.';

class ChikitshaaLogo extends StatelessWidget {
  const ChikitshaaLogo({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/chikitshaa_logo.png',
        width: width,
        height: height,
        fit: fit,
        semanticLabel:
            'Chikitshaa — Bridging Gaps, Building Healthier Communities',
      );
}

class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    required this.title,
    required this.subtitle,
    super.key,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 12,
          spacing: 16,
          children: [
            SizedBox(
              width: action == null ? double.infinity : 700,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: AppColors.navy,
                          fontSize: 26,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.muted,
                        ),
                  ),
                ],
              ),
            ),
            if (action != null) action!,
          ],
        ),
      );
}

class SearchFilterToolbar extends StatelessWidget {
  const SearchFilterToolbar({
    required this.controller,
    required this.hintText,
    required this.onSubmitted,
    super.key,
    this.filters = const [],
    this.onChanged,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onSubmitted;
  final List<Widget> filters;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final search = TextField(
                controller: controller,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: hintText,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    onPressed: () => onSubmitted(controller.text),
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ),
              );
              if (filters.isEmpty || constraints.maxWidth < 1120) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    search,
                    if (filters.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: filters),
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 10),
                  ...filters,
                ],
              );
            },
          ),
        ),
      );
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.trim().toUpperCase().replaceAll('_', ' ');
    final label = normalized
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : '${word[0]}${word.substring(1).toLowerCase()}')
        .join(' ');
    final (foreground, background) = switch (normalized) {
      'ACTIVE' || 'COMPLETED' || 'CONFIRMED' || 'ENABLED' || 'ATTENDED' => (
          AppColors.success,
          const Color(0xFFE9F5EF)
        ),
      'OVERDUE' ||
      'PENDING' ||
      'PENDING ACTIVATION' ||
      'SCHEDULED' ||
      'RESCHEDULED' =>
        (AppColors.warning, const Color(0xFFFFF4DF)),
      'INACTIVE' ||
      'REVOKED' ||
      'EXPIRED' ||
      'ACTIVATION EXPIRED' ||
      'CANCELLED' ||
      'DISABLED' ||
      'MISSED' =>
        (AppColors.danger, const Color(0xFFFFEEEE)),
      _ => (AppColors.tealDark, AppColors.mint),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            if (action != null)
              TextButton(
                onPressed: onAction,
                child: Text(action!),
              ),
          ],
        ),
      );
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    this.color = AppColors.teal,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 21),
              const SizedBox(height: 12),
              Text(value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w800,
                      )),
              const SizedBox(height: 3),
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.muted)),
            ],
          ),
        ),
      );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final ReferralStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color foreground, Color background) = switch (status) {
      ReferralStatus.completed => (AppColors.success, const Color(0xFFE9F5EF)),
      ReferralStatus.escalated => (AppColors.danger, const Color(0xFFFFEEEE)),
      ReferralStatus.doctorUpdatePending => (
          AppColors.warning,
          const Color(0xFFFFF4DF)
        ),
      ReferralStatus.attendanceConfirmed => (
          AppColors.tealDark,
          const Color(0xFFE8F5F4)
        ),
      ReferralStatus.scheduled => (AppColors.navy, const Color(0xFFEAF0F7)),
      ReferralStatus.created => (AppColors.muted, const Color(0xFFF0F2F4)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
        child: Column(
          children: [
            Icon(icon, size: 42, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(title,
                style: const TextStyle(
                    color: AppColors.navy, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, height: 1.4)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 132,
              child: Text(label,
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

String formatDate(DateTime? date) {
  if (date == null) return 'Not scheduled';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}
