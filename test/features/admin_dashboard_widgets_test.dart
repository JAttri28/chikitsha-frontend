import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swasthya_setu/core/app_theme.dart';
import 'package:swasthya_setu/features/admin/admin_dashboard_widgets.dart';

void main() {
  test('derives role distribution from returned backend counts', () {
    final roles = buildAdminRoleDistribution({
      'users': 12,
      'patients': 6,
      'doctors': 3,
      'asha_workers': 2,
    });

    expect(roles.map((role) => (role.role, role.count)), [
      ('Admin', 1),
      ('Doctor', 3),
      ('ASHA', 2),
      ('Patient', 6),
    ]);
  });

  test('rejects inconsistent backend role totals', () {
    expect(
      () => buildAdminRoleDistribution({
        'users': 2,
        'patients': 2,
        'doctors': 1,
        'asha_workers': 0,
      }),
      throwsFormatException,
    );
  });

  testWidgets('renders a zero-account distribution without a chart error',
      (tester) async {
    final roles = buildAdminRoleDistribution({
      'users': 0,
      'patients': 0,
      'doctors': 0,
      'asha_workers': 0,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminUserDistributionChart(roles: roles),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.data == '0' &&
            widget.style?.fontSize == 24,
      ),
      findsOneWidget,
    );
    expect(find.text('accounts'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('0%'), findsNWidgets(4));
  });

  testWidgets('admin overview widgets fit mobile, tablet, and desktop widths',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final roles = buildAdminRoleDistribution({
      'users': 12,
      'patients': 6,
      'doctors': 3,
      'asha_workers': 2,
    });
    const viewports = [
      Size(390, 844),
      Size(768, 1024),
      Size(1280, 900),
    ];

    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(
                    height: 150,
                    child: AdminOverviewMetricCard(
                      label: 'Total users',
                      value: '12',
                      icon: Icons.groups_2_outlined,
                      accentColor: Colors.green,
                    ),
                  ),
                  AdminUserDistributionChart(roles: roles),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total users'), findsOneWidget);
      expect(find.text('User distribution'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('admin user table remains scrollable and readable responsively',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const viewports = [
      Size(390, 844),
      Size(768, 1024),
      Size(1280, 900),
    ];
    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminUsersTable(
              users: [
                {
                  'id': 'account-1',
                  'full_name': 'Sample Account',
                  'phone': '1234567890',
                  'role': 'DOCTOR',
                  'is_active': true,
                  'activation_complete': true,
                  'created_at': '2026-01-15T10:00:00Z',
                },
              ],
              currentUserId: '',
              busyUserIds: const {},
              onView: (_) {},
              onEdit: (_) {},
              onToggleStatus: (_) {},
              onRegenerateActivation: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sample Account'), findsOneWidget);
      expect(find.text('Doctor'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(tester.getSize(find.byType(Card).first).width, viewport.width);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('account action menu dispatches existing actions',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminUsersTable(
            users: [
              {
                'id': 'account-1',
                'full_name': 'Sample Account',
                'phone': '1234567890',
                'role': 'DOCTOR',
                'is_active': true,
                'activation_complete': false,
                'created_at': '2026-01-15T10:00:00Z',
              },
            ],
            currentUserId: '',
            busyUserIds: const {},
            onView: (_) => actions.add('view'),
            onEdit: (_) => actions.add('edit'),
            onToggleStatus: (_) => actions.add('toggle'),
            onRegenerateActivation: (_) => actions.add('activation'),
          ),
        ),
      ),
    );

    Future<void> selectAction(String label) async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      if (label == 'Deactivate account') {
        final action = tester.widget<Text>(find.text(label));
        expect(action.style?.color, AppColors.danger);
      }
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await selectAction('View details');
    await selectAction('Edit profile');
    await selectAction('Deactivate account');
    await selectAction('Regenerate activation token');

    expect(actions, ['view', 'edit', 'toggle', 'activation']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('audit table remains scrollable at mobile and desktop widths',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const viewports = [Size(390, 844), Size(1280, 900)];
    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AdminAuditTable(
              logs: [
                {
                  'created_at': '2026-01-15T10:00:00Z',
                  'action': 'ACCOUNT_UPDATED',
                  'actor_name': 'Admin User',
                  'actor_role': 'ADMIN',
                  'resource_type': 'account',
                  'resource_id': 'account-1',
                },
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account Updated'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('quick create cards invoke their matching actions responsively',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final created = <String>[];
    const viewports = [
      Size(390, 844),
      Size(768, 1024),
      Size(1280, 900),
    ];
    for (final viewport in viewports) {
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: AdminQuickCreate(
                busyKind: null,
                onCreateAdmin: () => created.add('admin'),
                onCreateAsha: () => created.add('asha'),
                onCreateDoctor: () => created.add('doctor'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quick Create'), findsOneWidget);
      expect(find.text('Create Admin'), findsOneWidget);
      expect(find.text('Create ASHA Worker'), findsOneWidget);
      expect(find.text('Create Doctor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    tester.view.physicalSize = viewports.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: AdminQuickCreate(
              busyKind: null,
              onCreateAdmin: () => created.add('admin'),
              onCreateAsha: () => created.add('asha'),
              onCreateDoctor: () => created.add('doctor'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('admin-quick-create-admin')));
    await tester.tap(find.byKey(const ValueKey('admin-quick-create-asha')));
    await tester.tap(find.byKey(const ValueKey('admin-quick-create-doctor')));
    expect(created, ['admin', 'asha', 'doctor']);
    expect(tester.takeException(), isNull);

    final keyboardCreated = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminQuickCreate(
            busyKind: null,
            onCreateAdmin: () => keyboardCreated.add('admin'),
            onCreateAsha: () => keyboardCreated.add('asha'),
            onCreateDoctor: () => keyboardCreated.add('doctor'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(keyboardCreated, ['admin']);
    expect(tester.takeException(), isNull);
  });
}
