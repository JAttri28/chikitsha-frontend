import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/patient_localization.dart';
import '../../core/widgets.dart';
import '../admin/admin_dashboard_widgets.dart';
import 'patient_timeline.dart';
import '../assistant/health_agent_screen.dart';
import '../location/location_selector.dart';
import 'doctor_professional_fields.dart';
import 'patient_condition_statements.dart';

class _AppointmentAvailability {
  const _AppointmentAvailability({
    required this.availableSlots,
    required this.bookedSlots,
  });

  final List<DateTime> availableSlots;
  final List<DateTimeRange> bookedSlots;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  Map<String, dynamic>? _user;
  bool _loading = true;
  String? _error;
  String? _notificationCountError;
  int _unreadNotificationCount = 0;
  int _index = 0;
  String _patientLanguage = 'en';
  final _languageStorage = const FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      await ApiClient.instance.restoreSession();
      final savedLanguage = await _languageStorage.read(
        key: 'patient_dashboard_language',
      );
      final user = await ApiClient.instance.get('/users/me');
      if (!mounted) return;
      setState(() {
        _user = user;
        if (savedLanguage == 'en' ||
            savedLanguage == 'hi' ||
            savedLanguage == 'ta') {
          _patientLanguage = savedLanguage!;
        }
        _loading = false;
      });
      final role = (user['role'] ?? '').toString().toUpperCase();
      if (role == 'ASHA' || role == 'PATIENT') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadNotificationCount(role);
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      final sessionRejected =
          error.statusCode == 401 || error.statusCode == 403;
      if (sessionRejected) await ApiClient.instance.clearSession();
      setState(() {
        _error = error.message;
        _loading = false;
      });
      if (sessionRejected) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
          }
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not load your workspace. Check the connection and retry.';
        _loading = false;
      });
    }
  }

  Future<void> _retryLoadUser() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _loadUser();
  }

  Future<void> _selectPatientLanguage(String languageCode) async {
    setState(() => _patientLanguage = languageCode);
    await _languageStorage.write(
      key: 'patient_dashboard_language',
      value: languageCode,
    );
  }

  Future<void> _signOut() async {
    await ApiClient.instance.clearSession();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  Future<void> _loadNotificationCount(String role) async {
    final path =
        role == 'ASHA' ? '/asha/notifications' : '/patients/me/notifications';
    try {
      final notifications = await ApiClient.instance.getList(path);
      if (!mounted) return;
      setState(() {
        _unreadNotificationCount = notifications
            .where((value) => value is Map && value['is_read'] != true)
            .length;
        _notificationCountError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _notificationCountError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_user == null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? 'Please sign in again.'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _retryLoadUser,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final role = (_user!['role'] ?? '').toString().toUpperCase();
    final tabs = switch (role) {
      'ASHA' => [
          'Overview',
          'Patients',
          'Appointments',
          'Follow-ups',
          'Messages',
          'Notifications',
          'Health Agent',
          'Profile'
        ],
      'DOCTOR' => [
          'Overview',
          'Appointments',
          'Patients',
          'Follow-ups',
          'Health Agent',
          'Profile'
        ],
      'PATIENT' => [
          'Overview',
          'Appointments',
          'Prescriptions',
          'Records',
          'Reports',
          'Follow-ups',
          'Timeline',
          'Messages',
          'Notifications',
          'Health Agent',
          'Profile'
        ],
      'ADMIN' => [
          'Overview',
          'Users',
          'Doctor access',
          'Audit logs',
          'Profile'
        ],
      _ => ['Overview'],
    };
    if (_index >= tabs.length) _index = 0;
    void onOpenPatients() {
      final patientsIndex = tabs.indexOf('Patients');
      if (patientsIndex >= 0) setState(() => _index = patientsIndex);
    }

    void onSelectTab(String tab) {
      final tabIndex = tabs.indexOf(tab);
      if (tabIndex >= 0) setState(() => _index = tabIndex);
    }

    final isWide = MediaQuery.sizeOf(context).width >= 1000;
    final userName = (_user!['full_name'] ?? 'User').toString().trim();
    return Scaffold(
      key: _scaffoldKey,
      drawer: isWide
          ? null
          : Drawer(
              width: role == 'ADMIN' ? 250 : 288,
              child: SafeArea(
                child: _buildWorkspaceSidebar(
                  tabs: tabs,
                  role: role,
                  userName: userName,
                  inDrawer: true,
                ),
              ),
            ),
      appBar: AppBar(
        toolbarHeight: role == 'ADMIN' ? 60 : 72,
        automaticallyImplyLeading: false,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppColors.border),
        ),
        leading: isWide
            ? null
            : IconButton(
                tooltip: _patientLabel('Open navigation'),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              ),
        title: isWide
            ? role == 'ADMIN'
                ? Row(
                    children: [
                      const SizedBox(
                        width: 112,
                        height: 38,
                        child: ChikitshaaLogo(),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          _patientLabel(tabs[_index]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _patientLabel('$role WORKSPACE'),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        _patientLabel(tabs[_index]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 92,
                    height: 30,
                    child: ChikitshaaLogo(),
                  ),
                  Text(
                    _patientLabel(tabs[_index]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
        actions: [
          if (tabs.contains('Notifications'))
            Badge(
              isLabelVisible: _unreadNotificationCount > 0 ||
                  _notificationCountError != null,
              label: Text(
                _notificationCountError != null
                    ? '!'
                    : _unreadNotificationCount > 99
                        ? '99+'
                        : '$_unreadNotificationCount',
              ),
              child: IconButton(
                tooltip: _notificationCountError == null
                    ? _patientLabel('Notifications')
                    : _patientLabel('Notification count unavailable'),
                onPressed: () {
                  final notificationsIndex = tabs.indexOf('Notifications');
                  if (notificationsIndex >= 0) {
                    setState(() => _index = notificationsIndex);
                  }
                },
                icon: const Icon(Icons.notifications_none_rounded),
              ),
            ),
          if (role == 'PATIENT')
            PopupMenuButton<String>(
              tooltip: patientTranslation('Language', _patientLanguage),
              initialValue: _patientLanguage,
              onSelected: _selectPatientLanguage,
              icon: const Icon(Icons.language),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'hi', child: Text('हिन्दी')),
                PopupMenuItem(value: 'ta', child: Text('தமிழ்')),
              ],
            ),
          PopupMenuButton<String>(
            tooltip: _patientLabel('Account menu'),
            onSelected: (value) {
              if (value == 'profile') {
                final profileIndex = tabs.indexOf('Profile');
                if (profileIndex >= 0) setState(() => _index = profileIndex);
              } else if (value == 'sign_out') {
                _signOut();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(_patientLabel('Profile')),
                ),
              ),
              PopupMenuItem(
                value: 'sign_out',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout_rounded),
                  title: Text(_patientLabel('Sign out')),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  if (MediaQuery.sizeOf(context).width >= 760) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: AppColors.mint,
                    child: Text(
                      userName.isEmpty ? 'U' : userName[0].toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.tealDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 250,
                  child: _buildWorkspaceSidebar(
                    tabs: tabs,
                    role: role,
                    userName: userName,
                  ),
                ),
                const VerticalDivider(
                    width: 1, thickness: 1, color: AppColors.border),
                Expanded(
                  child: BackendTab(
                    role: role,
                    tab: tabs[_index],
                    user: _user!,
                    languageCode: _patientLanguage,
                    onOpenPatients: onOpenPatients,
                    onSelectTab: onSelectTab,
                    onNotificationsChanged: () => _loadNotificationCount(role),
                  ),
                ),
              ],
            )
          : BackendTab(
              role: role,
              tab: tabs[_index],
              user: _user!,
              languageCode: _patientLanguage,
              onOpenPatients: onOpenPatients,
              onSelectTab: onSelectTab,
              onNotificationsChanged: () => _loadNotificationCount(role),
            ),
      bottomNavigationBar: isWide ? null : _buildBottomNavigation(tabs),
    );
  }

  Widget _buildWorkspaceSidebar({
    required List<String> tabs,
    required String role,
    required String userName,
    bool inDrawer = false,
  }) {
    final isAdmin = role == 'ADMIN';
    return Material(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                const Expanded(
                  child: SizedBox(
                    height: 42,
                    child: ChikitshaaLogo(),
                  ),
                ),
                if (inDrawer)
                  IconButton(
                    tooltip: _patientLabel('Close navigation'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
          if (!isAdmin)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(_patientLabel('Sign out')),
              ),
            ),
          if (!isAdmin)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mutedSurface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.grid_view_rounded,
                        size: 16, color: AppColors.teal),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        _patientLabel('$role WORKSPACE'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              _patientLabel('WORKSPACE'),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (var index = 0; index < tabs.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: ListTile(
                      dense: true,
                      selected: _index == index,
                      selectedTileColor: AppColors.mint,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      leading: Icon(
                        _icon(tabs[index]),
                        color: _index == index
                            ? AppColors.tealDark
                            : AppColors.muted,
                        size: 19,
                      ),
                      title: Text(
                        _patientLabel(tabs[index]),
                        style: TextStyle(
                          color: _index == index
                              ? AppColors.tealDark
                              : AppColors.ink,
                          fontSize: 13,
                          fontWeight: _index == index
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      onTap: () {
                        if (inDrawer) Navigator.pop(context);
                        setState(() => _index = index);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.mint,
                  child: Text(
                    userName.isEmpty ? 'U' : userName[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.tealDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName.isEmpty ? 'Account' : userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _patientLabel(role),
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
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation(List<String> tabs) {
    if (tabs.length <= 4) {
      return NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: tabs
            .map((tab) => NavigationDestination(
                icon: Icon(_icon(tab)), label: _patientLabel(tab)))
            .toList(),
      );
    }

    return NavigationBar(
      selectedIndex: _index < 3 ? _index : 3,
      onDestinationSelected: (index) {
        if (index < 3) {
          setState(() => _index = index);
        } else {
          _showMoreSections(tabs);
        }
      },
      destinations: [
        for (final tab in tabs.take(3))
          NavigationDestination(
              icon: Icon(_icon(tab)), label: _patientLabel(tab)),
        NavigationDestination(
            icon: const Icon(Icons.more_horiz_rounded),
            label: _patientLabel('More')),
      ],
    );
  }

  void _showMoreSections(List<String> tabs) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Text(_patientLabel('Workspace'),
                  style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
            ),
            for (var index = 3; index < tabs.length; index++)
              ListTile(
                leading: Icon(_icon(tabs[index]), color: AppColors.tealDark),
                title: Text(_patientLabel(tabs[index])),
                selected: _index == index,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _index = index);
                },
              ),
          ],
        ),
      ),
    );
  }

  String _patientLabel(String label) =>
      (_user?['role']?.toString().toUpperCase() == 'PATIENT')
          ? patientTranslation(label, _patientLanguage)
          : label;

  IconData _icon(String tab) => switch (tab) {
        'Overview' => Icons.home_outlined,
        'Patients' => Icons.people_outline,
        'Appointments' => Icons.calendar_month_outlined,
        'Records' => Icons.folder_outlined,
        'Messages' => Icons.message_outlined,
        'Follow-ups' => Icons.event_available_outlined,
        'Timeline' => Icons.timeline_rounded,
        'Notifications' => Icons.notifications_outlined,
        'Reports' => Icons.description_outlined,
        'Prescriptions' => Icons.medication_outlined,
        'Users' => Icons.manage_accounts_outlined,
        'Doctor access' => Icons.lock_open_outlined,
        'Audit logs' => Icons.fact_check_outlined,
        'Health Agent' => Icons.auto_awesome_outlined,
        _ => Icons.person_outline
      };
}

class BackendTab extends StatefulWidget {
  const BackendTab({
    super.key,
    required this.role,
    required this.tab,
    required this.user,
    required this.languageCode,
    required this.onOpenPatients,
    required this.onSelectTab,
    required this.onNotificationsChanged,
  });
  final String role;
  final String tab;
  final Map<String, dynamic> user;
  final String languageCode;
  final VoidCallback onOpenPatients;
  final ValueChanged<String> onSelectTab;
  final VoidCallback onNotificationsChanged;
  @override
  State<BackendTab> createState() => _BackendTabState();
}

class _BackendTabState extends State<BackendTab> {
  Future<dynamic>? _future;
  Future<Map<String, dynamic>>? _serviceHealthFuture;
  String? _path;
  final Map<String, Future<Map<String, dynamic>>> _patientProfileLookups = {};
  final _adminSearchController = TextEditingController();
  final _workspaceSearchController = TextEditingController();
  Timer? _adminSearchDebounce;
  String? _adminRoleFilter;
  String? _adminStatusFilter;
  String? _doctorAccessStatusFilter;
  String? _auditActionFilter;
  String? _auditActorFilter;
  DateTimeRange? _doctorAccessDateRange;
  DateTimeRange? _auditDateRange;
  String _workspaceSearchTerm = '';
  final Set<String> _busyAdminUserActions = {};
  final Set<String> _busyGrantActions = {};
  String? _creatingStaffKind;
  bool _loadingMorePatients = false;
  bool _loadingGrantCandidates = false;
  bool _submittingGrant = false;

  @override
  void dispose() {
    _adminSearchDebounce?.cancel();
    _adminSearchController.dispose();
    _workspaceSearchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BackendTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role || oldWidget.tab != widget.tab) _load();
    if (oldWidget.languageCode != widget.languageCode) setState(() {});
  }

  String _t(String text) => widget.role == 'PATIENT'
      ? patientTranslation(text, widget.languageCode)
      : text;

  void _load() {
    if (widget.tab == 'Health Agent') {
      _path = null;
      _future = null;
      return;
    }
    _path = _endpoint();
    if (_path != null) _future = _fetch(_path!);
    _serviceHealthFuture = widget.role == 'ADMIN' && widget.tab == 'Overview'
        ? ApiClient.instance.getServiceHealth()
        : null;
  }

  void _refreshServiceHealth() {
    setState(() {
      _serviceHealthFuture = ApiClient.instance.getServiceHealth();
    });
  }

  String? _endpoint() {
    switch (widget.role) {
      case 'ASHA':
        return switch (widget.tab) {
          'Overview' => '/asha/profile',
          'Patients' => '/asha/patients?page=1&page_size=50',
          'Appointments' => '/asha/appointments',
          'Follow-ups' => '/asha/follow-ups',
          'Messages' => '/asha/messages',
          'Notifications' => '/asha/notifications',
          _ => '/users/me'
        };
      case 'DOCTOR':
        return switch (widget.tab) {
          'Overview' || 'Appointments' => '/doctors/appointments',
          'Patients' => '/doctors/patients',
          'Follow-ups' => '/doctors/follow-ups',
          _ => '/users/me'
        };
      case 'PATIENT':
        return switch (widget.tab) {
          'Overview' => '/patients/me/dashboard',
          'Appointments' => '/patients/me/appointments',
          'Prescriptions' => '/patients/me/prescriptions',
          'Records' => '/patients/me/treatment-history',
          'Reports' => '/patients/me/dashboard',
          'Follow-ups' => '/patients/me/treatment-history',
          'Timeline' => '/patients/me/dashboard',
          'Messages' => '/patients/me/messages',
          'Notifications' => '/patients/me/notifications',
          'Profile' => '/patients/me/profile',
          _ => '/users/me'
        };
      case 'ADMIN':
        return switch (widget.tab) {
          'Overview' => '/admin/statistics',
          'Users' => '/admin/users',
          'Doctor access' => '/admin/doctor-access',
          'Audit logs' => '/admin/audit-logs',
          _ => '/users/me'
        };
      default:
        return '/users/me';
    }
  }

  double _dialogContentMaxHeight(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight = media.size.height - media.viewInsets.bottom - 200;
    return availableHeight > 120 ? availableHeight : 120;
  }

  Future<dynamic> _fetch(String path) async {
    if (widget.role == 'ASHA' && widget.tab == 'Overview') {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get('/asha/profile'),
        ApiClient.instance.get('/asha/patients', query: const {
          'page': '1',
          'page_size': '100',
        }),
        ApiClient.instance.getList('/asha/appointments'),
        ApiClient.instance.getList('/asha/follow-ups'),
      ]);
      final patients = results[1] is Map
          ? (results[1] as Map)['items'] ?? const <dynamic>[]
          : const <dynamic>[];
      final appointments = results[2] as List;
      final followUps = results[3] as List;
      final now = DateTime.now();
      return <String, dynamic>{
        'profile': results[0],
        'appointments': appointments,
        'follow_ups': followUps,
        'assigned_patient_count': patients is List ? patients.length : 0,
        'appointment_count': appointments.length,
        'today_appointment_count': appointments.where((value) {
          if (value is! Map) return false;
          final scheduledAt = DateTime.tryParse(
            value['scheduled_at']?.toString() ?? '',
          );
          return scheduledAt != null &&
              scheduledAt.year == now.year &&
              scheduledAt.month == now.month &&
              scheduledAt.day == now.day;
        }).length,
        'pending_follow_up_count': followUps.where((value) {
          if (value is! Map) return false;
          return _followUpDisplayStatus(Map<String, dynamic>.from(value)) ==
              'PENDING';
        }).length,
        'overdue_follow_up_count': followUps.where((value) {
          if (value is! Map) return false;
          return _followUpDisplayStatus(Map<String, dynamic>.from(value)) ==
              'OVERDUE';
        }).length,
      };
    }
    if (widget.role == 'ASHA' && widget.tab == 'Patients') {
      final query = <String, String>{'page': '1', 'page_size': '50'};
      final search = _workspaceSearchController.text.trim();
      if (search.isNotEmpty) query['search'] = search;
      return ApiClient.instance.get('/asha/patients', query: query);
    }
    if (widget.role == 'PATIENT' && widget.tab == 'Reports') {
      final dashboard = await ApiClient.instance.get('/patients/me/dashboard');
      final patientId = dashboard['patient_id']?.toString();
      if (patientId == null) return <dynamic>[];
      return ApiClient.instance.getList('/patients/$patientId/reports');
    }
    if (widget.role == 'PATIENT' && widget.tab == 'Records') {
      final dashboard = await ApiClient.instance.get('/patients/me/dashboard');
      final patientId = dashboard['patient_id']?.toString();
      if (patientId == null) return <String, dynamic>{};
      final results = await Future.wait<dynamic>([
        ApiClient.instance.getList('/patients/$patientId/vitals'),
        ApiClient.instance.getList('/patients/$patientId/medical-history'),
        ApiClient.instance.getList('/patients/$patientId/allergies'),
        ApiClient.instance
            .getList('/patients/$patientId/medications', query: const {
          'active_only': 'false',
        }),
        ApiClient.instance.get('/patients/me/treatment-history'),
        ApiClient.instance.getList('/patients/$patientId/condition-statements'),
      ]);
      final treatment = results[4] as Map;
      return <String, dynamic>{
        'patient_id': patientId,
        'vitals': results[0],
        'medical_history': results[1],
        'allergies': results[2],
        'medications': results[3],
        'consultations': treatment['consultations'] ?? const <dynamic>[],
        'prescriptions': treatment['prescriptions'] ?? const <dynamic>[],
        'follow_ups': treatment['follow_ups'] ?? const <dynamic>[],
        'condition_statements': results[5],
      };
    }
    if (widget.role == 'PATIENT' && widget.tab == 'Overview') {
      final dashboard = await ApiClient.instance.get('/patients/me/dashboard');
      final patientId = dashboard['patient_id']?.toString();
      if (patientId == null) {
        throw StateError('Patient dashboard did not include a patient ID.');
      }
      final results = await Future.wait<dynamic>([
        ApiClient.instance.getList('/patients/me/notifications'),
        ApiClient.instance.getList('/patients/$patientId/condition-statements'),
        ApiClient.instance.get('/patients/me/treatment-history'),
      ]);
      dashboard['notifications'] = results[0];
      dashboard['condition_statements'] = results[1];
      dashboard['follow_ups'] =
          (results[2] as Map)['follow_ups'] ?? const <dynamic>[];
      return dashboard;
    }
    if (widget.role == 'PATIENT' && widget.tab == 'Timeline') {
      final dashboard = await ApiClient.instance.get('/patients/me/dashboard');
      final patientId = dashboard['patient_id']?.toString();
      if (patientId == null) {
        throw StateError('Patient dashboard did not include a patient ID.');
      }
      final results = await Future.wait<dynamic>([
        ApiClient.instance.getList('/patients/me/appointments'),
        ApiClient.instance.get('/patients/me/treatment-history'),
        ApiClient.instance.getList('/patients/$patientId/reports'),
        ApiClient.instance.getList('/patients/$patientId/vitals'),
        ApiClient.instance.getList('/patients/$patientId/condition-statements'),
      ]);
      final treatment = results[1] as Map;
      return <String, dynamic>{
        'appointments': results[0],
        'follow_ups': treatment['follow_ups'] ?? const <dynamic>[],
        'consultations': treatment['consultations'] ?? const <dynamic>[],
        'prescriptions': treatment['prescriptions'] ?? const <dynamic>[],
        'reports': results[2],
        'vitals': results[3],
        'condition_statements': results[4],
      };
    }
    if (widget.role == 'PATIENT' && widget.tab == 'Follow-ups') {
      final history =
          await ApiClient.instance.get('/patients/me/treatment-history');
      return history['follow_ups'] ?? const <dynamic>[];
    }
    if (widget.role == 'ADMIN' && widget.tab == 'Profile') {
      final userId = widget.user['user_id']?.toString();
      if (userId == null || userId.isEmpty) {
        throw StateError('The authenticated Admin profile has no user ID.');
      }
      final results = await Future.wait<Map<String, dynamic>>([
        ApiClient.instance.get('/users/me'),
        ApiClient.instance.get('/admin/users/$userId'),
      ]);
      return {
        ...results[1],
        'preferred_language': results[0]['preferred_language'],
      };
    }
    if (widget.role == 'ADMIN' && widget.tab == 'Users') {
      final query = <String, String>{};
      final search = _adminSearchController.text.trim();
      if (search.isNotEmpty) query['search'] = search;
      if (_adminRoleFilter != null) query['role'] = _adminRoleFilter!;
      return ApiClient.instance.getList('/admin/users', query: query);
    }
    if (widget.role == 'DOCTOR' && widget.tab == 'Overview') {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get('/users/me'),
        ApiClient.instance.getList('/doctors/appointments'),
        ApiClient.instance.getList('/doctors/patients'),
        ApiClient.instance.getList('/doctors/follow-ups'),
      ]);
      final appointments = results[1] as List;
      final patients = results[2] as List;
      final followUps = results[3] as List;
      final now = DateTime.now();
      final pending = appointments.where((appointment) {
        if (appointment is! Map) return false;
        final status = appointment['status']?.toString().toUpperCase();
        return status == 'SCHEDULED' ||
            status == 'CONFIRMED' ||
            status == 'RESCHEDULED';
      }).length;
      return <String, dynamic>{
        'profile': results[0],
        'appointment_count': appointments.length,
        'authorized_patient_count': patients.length,
        'pending_appointment_count': pending,
        'appointments': appointments,
        'follow_ups': followUps,
        'today_appointment_count': appointments.where((appointment) {
          if (appointment is! Map) return false;
          final scheduledAt = DateTime.tryParse(
            appointment['scheduled_at']?.toString() ?? '',
          );
          return scheduledAt != null &&
              scheduledAt.year == now.year &&
              scheduledAt.month == now.month &&
              scheduledAt.day == now.day;
        }).length,
        'pending_follow_up_count': followUps.where((value) {
          if (value is! Map) return false;
          final status =
              _followUpDisplayStatus(Map<String, dynamic>.from(value));
          return status == 'PENDING' || status == 'OVERDUE';
        }).length,
      };
    }
    if (path.contains('?')) {
      final uri = Uri.parse(path);
      return ApiClient.instance.get(uri.path, query: uri.queryParameters);
    }
    if (path == '/doctors/appointments' ||
        path == '/doctors/patients' ||
        path == '/asha/appointments' ||
        path == '/asha/messages' ||
        path == '/asha/notifications' ||
        path == '/asha/follow-ups' ||
        path == '/patients/me/appointments' ||
        path == '/patients/me/follow-ups' ||
        path == '/patients/me/prescriptions' ||
        path == '/patients/me/messages' ||
        path == '/patients/me/notifications' ||
        path == '/doctors/follow-ups' ||
        path == '/admin/users' ||
        path == '/admin/audit-logs' ||
        path == '/admin/doctor-access') {
      return ApiClient.instance.getList(path);
    }
    return ApiClient.instance.get(path);
  }

  Future<void> _refresh() async {
    setState(() => _future = _fetch(_path!));
    await _future;
  }

  @override
  Widget build(BuildContext context) =>
      widget.tab == 'Health Agent' && widget.role != 'ADMIN'
          ? HealthAgentScreen(
              role: widget.role,
              languageCode: widget.languageCode,
            )
          : RefreshIndicator(
              onRefresh: _refresh,
              child: FutureBuilder<dynamic>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.cloud_off_outlined,
                                        color: AppColors.danger, size: 28),
                                    const SizedBox(height: 14),
                                    Text('Unable to load this section',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: 8),
                                    Text(snapshot.error.toString(),
                                        style: const TextStyle(
                                            color: AppColors.muted,
                                            height: 1.45)),
                                    const SizedBox(height: 16),
                                    OutlinedButton.icon(
                                      onPressed: _refresh,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Try again'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
              ],
            );
          }
          final data = snapshot.data;
          final width = MediaQuery.sizeOf(context).width;
          final horizontalPadding = widget.role == 'ADMIN'
              ? (width < 600 ? 16.0 : 24.0)
              : (width < 600 ? 18.0 : 32.0);
          final verticalPadding = widget.role == 'ADMIN' ? 18.0 : 28.0;
          return ListView(
            padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding, vertical: verticalPadding),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: widget.role == 'ADMIN' ? 1240 : 1320,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.tab == 'Overview')
                        _welcomeCard()
                      else
                        _pageHeader(),
                      if (widget.role == 'ADMIN' && widget.tab == 'Users') ...[
                        const SizedBox(height: 16),
                        AdminQuickCreate(
                          busyKind: _creatingStaffKind,
                          onCreateAdmin: () => createStaff('admin'),
                          onCreateAsha: () => createStaff('asha'),
                          onCreateDoctor: () => createStaff('doctor'),
                        ),
                        const SizedBox(height: 24),
                      ] else
                        SizedBox(height: widget.role == 'ADMIN' ? 12 : 24),
                      if ((widget.role == 'ASHA' && widget.tab == 'Patients') ||
                          (widget.role == 'DOCTOR' &&
                              widget.tab == 'Patients') ||
                          (widget.tab == 'Appointments' &&
                              {'ASHA', 'DOCTOR', 'PATIENT'}
                                  .contains(widget.role)) ||
                          (widget.tab == 'Follow-ups' &&
                              {'ASHA', 'DOCTOR', 'PATIENT'}
                                  .contains(widget.role)) ||
                          (widget.role == 'ADMIN' &&
                              (widget.tab == 'Doctor access' ||
                                  widget.tab == 'Audit logs')))
                        _workspaceSearchToolbar(data),
                      if (widget.role == 'ASHA' && widget.tab == 'Patients')
                        _actionButton('Register patient',
                            Icons.person_add_alt_1, registerPatient),
                      if (widget.role == 'DOCTOR' &&
                          widget.tab == 'Appointments')
                        _actionButton(
                            'Refresh appointments', Icons.refresh, _refresh),
                      if (widget.role == 'DOCTOR' && widget.tab == 'Follow-ups')
                        _actionButton(
                            'Refresh follow-ups', Icons.refresh, _refresh),
                      if (widget.role == 'ADMIN' && widget.tab == 'Users') ...[
                        _adminFilterBar(),
                        _adminUsersResultSummary(data),
                      ],
                      if (widget.role == 'ADMIN' &&
                          widget.tab == 'Doctor access')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed:
                                  _loadingGrantCandidates || _submittingGrant
                                      ? null
                                      : grantDoctorAccess,
                              icon: _loadingGrantCandidates || _submittingGrant
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.lock_open_outlined),
                              label: Text(
                                _loadingGrantCandidates
                                    ? 'Loading accounts…'
                                    : _submittingGrant
                                        ? 'Granting access…'
                                        : 'Grant doctor access',
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      widget.role == 'ADMIN' && widget.tab == 'Overview'
                          ? _renderAdminOverview(data)
                          : widget.role == 'ADMIN' &&
                                  widget.tab == 'Doctor access'
                              ? _renderDoctorAccess(data)
                              : widget.role == 'ADMIN' &&
                                      widget.tab == 'Audit logs'
                                  ? _renderAuditLogs(data)
                                  : widget.role == 'ASHA' &&
                                          widget.tab == 'Overview'
                                      ? _renderAshaOverview(data)
                                      : widget.role == 'DOCTOR' &&
                                              widget.tab == 'Overview'
                                          ? _renderDoctorOverview(data)
                                          : widget.tab == 'Profile'
                                              ? _renderProfile(data)
                                              : widget.role == 'DOCTOR' &&
                                                      widget.tab ==
                                                          'Appointments'
                                                  ? _renderDoctorAppointments(
                                                      data)
                                                  : widget.role == 'ASHA' &&
                                                          widget.tab ==
                                                              'Appointments'
                                                      ? _renderAshaAppointments(
                                                          data)
                                                      : widget.role ==
                                                                  'PATIENT' &&
                                                              widget.tab ==
                                                                  'Overview'
                                                          ? _renderPatientOverview(
                                                              data)
                                                          : widget.role ==
                                                                      'PATIENT' &&
                                                                  widget.tab ==
                                                                      'Appointments'
                                                              ? _renderPatientAppointments(
                                                                  data)
                                                              : widget.role ==
                                                                          'PATIENT' &&
                                                                      widget.tab ==
                                                                          'Prescriptions'
                                                                  ? _renderPatientPrescriptions(
                                                                      data)
                                                                  : widget.role ==
                                                                              'PATIENT' &&
                                                                          widget.tab ==
                                                                              'Records'
                                                                      ? _renderPatientTreatmentHistory(
                                                                          data)
                                                                      : widget.role == 'PATIENT' &&
                                                                              widget.tab ==
                                                                                  'Reports'
                                                                          ? _renderPatientReports(
                                                                              data)
                                                                          : widget.role == 'PATIENT' && widget.tab == 'Timeline'
                                                                              ? _renderPatientTimeline(data)
                                                                              : widget.role == 'PATIENT' && widget.tab == 'Messages'
                                                                                  ? _renderPatientMessages(data)
                                                                                  : widget.tab == 'Follow-ups' && widget.role == 'DOCTOR'
                                                                                      ? _renderDoctorFollowUps(data)
                                                                                      : widget.tab == 'Follow-ups' && widget.role == 'ASHA'
                                                                                          ? _renderAshaFollowUps(data)
                                                                                          : widget.tab == 'Follow-ups' && widget.role == 'PATIENT'
                                                                                              ? _renderPatientFollowUps(data)
                                                                                              : widget.role == 'ASHA' && widget.tab == 'Messages'
                                                                                                  ? _renderAshaMessages(data)
                                                                                                  : widget.tab == 'Notifications'
                                                                                                      ? _renderNotifications(data)
                                                                                                      : _renderData(data),
                    ],
                  ),
                ),
              ),
            ],
          );
                },
              ),
            );

  Widget _workspaceSearchToolbar(dynamic data) {
    final hint = switch ((widget.role, widget.tab)) {
      ('ASHA', 'Patients') ||
      ('DOCTOR', 'Patients') =>
        'Search patients by name, phone or ID',
      (_, 'Appointments') ||
      (_, 'Follow-ups') =>
        'Search patient, date or status',
      ('ADMIN', 'Doctor access') => 'Search patient or doctor',
      _ => 'Search audit activity',
    };
    final filters = <Widget>[];
    if (widget.role == 'ADMIN' && widget.tab == 'Doctor access') {
      filters.addAll([
        SizedBox(
          width: 190,
          child: DropdownButtonFormField<String>(
            value: _doctorAccessStatusFilter ?? 'ALL',
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('All statuses')),
              DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
              DropdownMenuItem(value: 'EXPIRED', child: Text('Expired')),
              DropdownMenuItem(value: 'REVOKED', child: Text('Revoked')),
            ],
            onChanged: (value) =>
                setState(() => _doctorAccessStatusFilter = value),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _selectWorkspaceDateRange(audit: false),
          icon: const Icon(Icons.date_range_rounded),
          label: Text(_dateRangeLabel(_doctorAccessDateRange)),
        ),
        TextButton.icon(
          onPressed: _clearWorkspaceFilters,
          icon: const Icon(Icons.clear_all_rounded),
          label: const Text('Clear filters'),
        ),
      ]);
    }
    if (widget.role == 'ADMIN' && widget.tab == 'Audit logs') {
      final records = data is List ? data : const <dynamic>[];
      final actions = records
          .whereType<Map>()
          .map((record) => record['action']?.toString())
          .whereType<String>()
          .where((action) => action.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      final actors = <String, String>{};
      for (final record in records.whereType<Map>()) {
        final id = record['actor_id']?.toString();
        if (id == null || id.isEmpty) continue;
        final name = record['actor_name']?.toString();
        final role = record['actor_role']?.toString();
        actors[id] = [
          if (name != null && name.isNotEmpty) name,
          if (role != null && role.isNotEmpty) role,
        ].join(' · ');
      }
      final sortedActors = actors.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      filters.addAll([
        SizedBox(
          width: 180,
          child: DropdownButtonFormField<String>(
            value: _auditActionFilter,
            decoration: const InputDecoration(labelText: 'Action'),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('All actions'),
              ),
              for (final action in actions)
                DropdownMenuItem(
                    value: action, child: Text(_humanizeAuditAction(action))),
            ],
            onChanged: (value) => setState(() => _auditActionFilter = value),
          ),
        ),
        SizedBox(
          width: 190,
          child: DropdownButtonFormField<String>(
            value: _auditActorFilter,
            decoration: const InputDecoration(labelText: 'User'),
            items: [
              const DropdownMenuItem(value: null, child: Text('All users')),
              for (final actor in sortedActors)
                DropdownMenuItem(
                  value: actor.key,
                  child: Text(
                    actor.value.isEmpty ? 'Unknown user' : actor.value,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _auditActorFilter = value),
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _selectWorkspaceDateRange(audit: true),
          icon: const Icon(Icons.date_range_rounded),
          label: Text(_dateRangeLabel(_auditDateRange)),
        ),
        TextButton.icon(
          onPressed: _clearWorkspaceFilters,
          icon: const Icon(Icons.clear_all_rounded),
          label: const Text('Clear filters'),
        ),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SearchFilterToolbar(
        controller: _workspaceSearchController,
        hintText: _t(hint),
        onSubmitted: _applyWorkspaceSearch,
        onChanged: widget.role == 'ADMIN' &&
                {'Doctor access', 'Audit logs'}.contains(widget.tab)
            ? _applyWorkspaceSearch
            : null,
        filters: filters,
      ),
    );
  }

  String _dateRangeLabel(DateTimeRange? range) {
    if (range == null) return 'Created date';
    return '${formatDay(range.start)}–${formatDay(range.end)}';
  }

  Future<void> _selectWorkspaceDateRange({required bool audit}) async {
    final current = audit ? _auditDateRange : _doctorAccessDateRange;
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: current,
      helpText: 'Filter by creation date',
    );
    if (range == null || !mounted) return;
    setState(() {
      if (audit) {
        _auditDateRange = range;
      } else {
        _doctorAccessDateRange = range;
      }
    });
  }

  void _clearWorkspaceFilters() {
    _workspaceSearchController.clear();
    setState(() {
      _workspaceSearchTerm = '';
      _doctorAccessStatusFilter = null;
      _doctorAccessDateRange = null;
      _auditActionFilter = null;
      _auditActorFilter = null;
      _auditDateRange = null;
    });
  }

  bool _isWithinDateRange(dynamic value, DateTimeRange? range) {
    if (range == null) return true;
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return false;
    final date = parsed.toLocal();
    final start =
        DateTime(range.start.year, range.start.month, range.start.day);
    final endExclusive = DateTime(
      range.end.year,
      range.end.month,
      range.end.day + 1,
    );
    return !date.isBefore(start) && date.isBefore(endExclusive);
  }

  void _applyWorkspaceSearch(String value) {
    setState(() {
      _workspaceSearchTerm = value.trim();
      if (widget.role == 'ASHA' && widget.tab == 'Patients') {
        _loadingMorePatients = false;
        _future = _fetch(_path!);
      }
    });
  }

  Future<void> _loadMoreAshaPatients() async {
    if (_loadingMorePatients || _future == null) return;
    final current = await _future;
    if (current is! Map ||
        current['has_next'] != true ||
        current['items'] is! List) {
      return;
    }

    setState(() => _loadingMorePatients = true);
    try {
      final page = (int.tryParse(current['page']?.toString() ?? '') ?? 1) + 1;
      final query = <String, String>{
        'page': page.toString(),
        'page_size': '50',
      };
      final search = _workspaceSearchController.text.trim();
      if (search.isNotEmpty) query['search'] = search;
      final next = await ApiClient.instance.get('/asha/patients', query: query);
      if (!mounted) return;
      final currentItems = current['items'] as List;
      final nextItems =
          next['items'] is List ? next['items'] as List : const [];
      setState(() {
        _future = Future<dynamic>.value({
          ...Map<String, dynamic>.from(current),
          'items': [...currentItems, ...nextItems],
          'page': next['page'] ?? page,
          'has_next': next['has_next'] == true,
        });
      });
    } catch (error) {
      if (mounted) _notice(error.toString());
    } finally {
      if (mounted) setState(() => _loadingMorePatients = false);
    }
  }

  Widget _pageHeader() {
    final description = switch (widget.tab) {
      'Patients' => 'Review the people in your care and their latest updates.',
      'Appointments' => 'Keep scheduled visits and care decisions organized.',
      'Follow-ups' => 'Track the next steps in each person’s care.',
      'Messages' => 'Stay connected with your care team and community.',
      'Notifications' =>
        'Review important updates about care and account activity.',
      'Users' => 'Manage platform accounts and their access.',
      'Doctor access' => 'Review and manage patient-doctor access grants.',
      'Audit logs' => 'Review a record of recent administrative activity.',
      'Prescriptions' => 'Review current and previous prescriptions.',
      'Records' => 'View your care history and recorded health information.',
      'Reports' => 'Access reports shared with you by your care team.',
      'Timeline' => 'Review chronological care events from your health record.',
      'Profile' => 'Review your account information and preferences.',
      _ => 'Your connected care workspace.',
    };
    return AppPageHeader(
      title: _t(widget.tab),
      subtitle: _t(description),
    );
  }

  Widget _welcomeCard() {
    final name = (widget.user['full_name'] ?? 'there').toString().trim();
    final description = switch (widget.role) {
      'ADMIN' => 'A clear view of your care network and platform activity.',
      'ASHA' => 'Everything you need to support your community’s care.',
      'DOCTOR' => 'Your clinical schedule and patient care, at a glance.',
      'PATIENT' => 'Your health journey, all in one place.',
      _ => 'Your connected care workspace.',
    };
    final greeting = widget.role == 'PATIENT'
        ? patientGreeting(name.isEmpty ? 'there' : name, widget.languageCode)
        : 'Hello, ${name.isEmpty ? 'there' : name}';
    if (widget.role == 'ADMIN') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'WELCOME BACK',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              greeting,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 21,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _t(description),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }
    final icon = switch (widget.role) {
      'ADMIN' => Icons.space_dashboard_outlined,
      'ASHA' => Icons.volunteer_activism_outlined,
      'DOCTOR' => Icons.medical_services_outlined,
      'PATIENT' => Icons.favorite_outline_rounded,
      _ => Icons.health_and_safety_outlined,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('WELCOME BACK'),
                    style: const TextStyle(
                      color: AppColors.teal,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    greeting,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 25,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _t(description),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: AppColors.teal, size: 24),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
          String label, IconData icon, VoidCallback action) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                  onPressed: action,
                  icon: Icon(icon),
                  label: Text(_t(label)))));

  Widget _adminFilterBar() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final search = TextField(
                controller: _adminSearchController,
                decoration: InputDecoration(
                  labelText: 'Search name, phone or email',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _adminSearchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _adminSearchController.clear();
                            _applyAdminFilter();
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
                onSubmitted: (_) => _applyAdminFilter(),
                onChanged: (_) => _scheduleAdminSearch(),
              );
              final roleFilter = DropdownButtonFormField<String>(
                value: _adminRoleFilter,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All roles')),
                  DropdownMenuItem(value: 'DOCTOR', child: Text('Doctor')),
                  DropdownMenuItem(value: 'ASHA', child: Text('ASHA')),
                  DropdownMenuItem(value: 'PATIENT', child: Text('Patient')),
                  DropdownMenuItem(value: 'ADMIN', child: Text('Admin')),
                ],
                onChanged: (value) {
                  setState(() => _adminRoleFilter = value);
                },
              );
              final statusFilter = DropdownButtonFormField<String>(
                value: _adminStatusFilter,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('All statuses')),
                  DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                  DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                  DropdownMenuItem(
                    value: 'PENDING_ACTIVATION',
                    child: Text('Pending activation'),
                  ),
                  DropdownMenuItem(
                    value: 'ACTIVATION_EXPIRED',
                    child: Text('Activation expired'),
                  ),
                ],
                onChanged: (value) {
                  setState(() => _adminStatusFilter = value);
                },
              );
              final applyButton = FilledButton.icon(
                onPressed: _applyAdminFilter,
                icon: const Icon(Icons.filter_list_rounded),
                label: const Text('Apply filters'),
              );
              final clearButton = OutlinedButton.icon(
                onPressed: _clearAdminFilters,
                icon: const Icon(Icons.clear_all_rounded),
                label: const Text('Clear filters'),
              );
              if (constraints.maxWidth >= 1120) {
                return Row(
                  children: [
                    Expanded(flex: 2, child: search),
                    const SizedBox(width: 8),
                    Expanded(child: roleFilter),
                    const SizedBox(width: 8),
                    Expanded(child: statusFilter),
                    const SizedBox(width: 8),
                    clearButton,
                    applyButton,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  search,
                  const SizedBox(height: 8),
                  if (constraints.maxWidth >= 620)
                    Row(
                      children: [
                        Expanded(child: roleFilter),
                        const SizedBox(width: 8),
                        Expanded(child: statusFilter),
                      ],
                    )
                  else ...[
                    roleFilter,
                    const SizedBox(height: 8),
                    statusFilter,
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.end,
                    children: [clearButton, applyButton],
                  ),
                ],
              );
            },
          ),
        ),
      );

  void _scheduleAdminSearch() {
    _adminSearchDebounce?.cancel();
    setState(() {});
    _adminSearchDebounce = Timer(
      const Duration(milliseconds: 350),
      _applyAdminFilter,
    );
  }

  void _applyAdminFilter() {
    _adminSearchDebounce?.cancel();
    if (widget.tab != 'Users') return;
    setState(() => _future = _fetch(_path!));
  }

  void _clearAdminFilters() {
    _adminSearchDebounce?.cancel();
    _adminSearchController.clear();
    setState(() {
      _adminRoleFilter = null;
      _adminStatusFilter = null;
      if (widget.tab == 'Users') _future = _fetch(_path!);
    });
  }

  void _openAdminUsers({String? role, String? status}) {
    _adminSearchDebounce?.cancel();
    _adminSearchController.clear();
    setState(() {
      _adminRoleFilter = role;
      _adminStatusFilter = status;
      if (widget.tab == 'Users') _future = _fetch(_path!);
    });
    widget.onSelectTab('Users');
  }

  Widget _adminUsersResultSummary(dynamic data) {
    final records = data is List
        ? data
        : data is Map && data['items'] is List
            ? data['items'] as List
            : const <dynamic>[];
    final filtered = _filterAdminUsers(records);
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.people_outline_rounded,
            color: AppColors.teal,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing ${filtered.length} of ${records.length} accounts returned by the backend · Up to 500 per request',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderData(dynamic data) {
    final response = data is Map<String, dynamic>
        ? data
        : data is Map
            ? Map<String, dynamic>.from(data)
            : null;
    if (response != null && response['items'] is List) {
      data = response['items'];
    }
    if (data is List) {
      var values = data;
      if (widget.role == 'DOCTOR' && widget.tab == 'Patients') {
        values = _filterBySearch(values, const [
          'full_name',
          'patient_name',
          'patient_code',
          'phone',
        ]);
      }
      if (widget.role == 'ADMIN' && widget.tab == 'Users') {
        values = _filterAdminUsers(values);
      }
      if (data.isEmpty) {
        return const EmptyState(
          title: 'No records found',
          message: 'Records will appear here when available.',
        );
      }
      if (values.isEmpty) {
        return const EmptyState(
          title: 'No matching records',
          message: 'Try adjusting the search or status filters.',
        );
      }
      if (widget.role == 'ADMIN' &&
          widget.tab == 'Users' &&
          MediaQuery.sizeOf(context).width >= 850) {
        return AdminUsersTable(
          users: values
              .whereType<Map>()
              .map((user) => Map<String, dynamic>.from(user))
              .toList(),
          currentUserId: widget.user['user_id']?.toString() ?? '',
          busyUserIds: _busyAdminUserActions,
          onView: _showAdminUserDetails,
          onEdit: _editAdminUser,
          onToggleStatus: changeAdminUserStatus,
          onRegenerateActivation: regenerateAdminActivation,
        );
      }
      final children = values.map<Widget>(_recordCard).toList();
      if (widget.role == 'ASHA' &&
          widget.tab == 'Patients' &&
          response?['has_next'] == true) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              onPressed: _loadingMorePatients ? null : _loadMoreAshaPatients,
              icon: _loadingMorePatients
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: Text(_loadingMorePatients ? 'Loading…' : 'Load more'),
            ),
          ),
        );
      }
      return Column(children: children);
    }
    if (data is Map) {
      return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: data.entries
              .where((e) => e.value != null && e.key != 'patient_id')
              .map((e) {
            final value = e.value;
            if (e.key == 'condition_statements' && value is List) {
              return PatientConditionStatementsSection(
                patientId: data['patient_id']?.toString() ?? '',
                statements: value,
                isPatient: true,
                uiLanguageCode: widget.languageCode,
              );
            }
            if (value is List) {
              return Card(
                  child: ExpansionTile(
                      title: Text(_pretty(e.key)),
                      children: value
                          .map((v) => Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(v is Map
                                  ? v.entries
                                      .map((x) =>
                                          '${_pretty(x.key)}: ${x.value}')
                                      .join(' · ')
                                  : v.toString())))
                          .toList()));
            }
            if (value is Map) {
              return Card(
                  child: ExpansionTile(title: Text(_pretty(e.key)), children: [
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(value.entries
                        .map((x) => '${_pretty(x.key)}: ${x.value}')
                        .join('\n')))
              ]));
            }
            return Card(
                child: ListTile(
                    title: Text(_pretty(e.key)),
                    subtitle: Text(value.toString())));
          }).toList());
    }
    return Text(data?.toString() ?? 'No data available.');
  }

  List<dynamic> _filterBySearch(List<dynamic> values, List<String> keys) {
    final query = _workspaceSearchTerm.toLowerCase();
    if (query.isEmpty) return values;
    return values.where((value) {
      if (value is! Map) return false;
      return keys.any((key) {
        if (key == 'display_status') {
          return _followUpDisplayStatus(Map<String, dynamic>.from(value))
              .toLowerCase()
              .contains(query);
        }
        dynamic current = value;
        for (final part in key.split('.')) {
          current = current is Map ? current[part] : null;
        }
        return current?.toString().toLowerCase().contains(query) ?? false;
      });
    }).toList();
  }

  List<dynamic> _filterAdminUsers(List<dynamic> values) {
    final status = _adminStatusFilter;
    if (status == null) return values;
    return values.where((value) {
      if (value is! Map) return false;
      final active = value['is_active'] == true;
      return switch (status) {
        'ACTIVE' => active && value['activation_complete'] != false,
        'INACTIVE' => !active,
        'PENDING_ACTIVATION' => active &&
            value['activation_complete'] == false &&
            value['activation_status'] != 'ACTIVATION_EXPIRED',
        'ACTIVATION_EXPIRED' =>
          value['activation_status'] == 'ACTIVATION_EXPIRED',
        _ => true,
      };
    }).toList();
  }

  Widget _renderAshaOverview(dynamic data) {
    if (data is! Map) return _renderData(data);
    final profile = data['profile'];
    final profileMap = profile is Map ? Map<String, dynamic>.from(profile) : {};
    final now = DateTime.now();
    final appointments = data['appointments'] is List
        ? data['appointments'] as List
        : const <dynamic>[];
    final todayAppointments = appointments.where((value) {
      if (value is! Map) return false;
      final scheduledAt =
          DateTime.tryParse(value['scheduled_at']?.toString() ?? '');
      return scheduledAt != null &&
          scheduledAt.year == now.year &&
          scheduledAt.month == now.month &&
          scheduledAt.day == now.day &&
          value['status'] != 'CANCELLED';
    }).toList();
    final followUps = data['follow_ups'] is List
        ? data['follow_ups'] as List
        : const <dynamic>[];
    final priorities = followUps
        .where((value) =>
            value is Map &&
            ['OVERDUE', 'PENDING'].contains(
              _followUpDisplayStatus(Map<String, dynamic>.from(value)),
            ))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _overviewHeading('Your community at a glance',
            'Prioritize today’s visits and follow-ups for your community.'),
        const SizedBox(height: 16),
        statPair(
          _statCard('Assigned patients',
              '${data['assigned_patient_count'] ?? 0}', Icons.people,
              color: AppColors.teal),
          _statCard("Today's appointments",
              '${data['today_appointment_count'] ?? 0}', Icons.event_available,
              color: AppColors.blue),
        ),
        const SizedBox(height: 12),
        statPair(
          _statCard(
            'Pending follow-ups',
            '${data['pending_follow_up_count'] ?? 0}',
            Icons.event_note_outlined,
            color: AppColors.warning,
          ),
          _statCard(
            'Overdue follow-ups',
            '${data['overdue_follow_up_count'] ?? 0}',
            Icons.notification_important_outlined,
            color: AppColors.danger,
          ),
        ),
        const SizedBox(height: 14),
        _careTeamConditionPrompt(),
        const SizedBox(height: 16),
        _overviewCareList(
          title: "Today's appointments",
          items: todayAppointments,
          emptyText: 'No appointments are scheduled for today.',
          appointmentList: true,
        ),
        const SizedBox(height: 12),
        _overviewCareList(
          title: 'Follow-up priorities',
          items: priorities,
          emptyText: 'No pending or overdue follow-ups.',
        ),
        if (profileMap.isNotEmpty) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  _iconTile(Icons.location_on_outlined, AppColors.teal),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profileMap['worker_code']?.toString() ??
                              'ASHA profile',
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            profileMap['village'],
                            profileMap['district'],
                            profileMap['state'],
                          ]
                              .where((value) =>
                                  value != null && value.toString().isNotEmpty)
                              .join(' · '),
                          style: const TextStyle(
                              color: AppColors.muted, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _renderAdminOverview(dynamic data) {
    if (data is! Map) return _renderData(data);
    const requiredCounts = [
      'users',
      'patients',
      'asha_workers',
      'doctors',
      'appointments',
      'active_accounts',
      'inactive_accounts',
      'eligible_doctors',
    ];
    final hasValidCounts = requiredCounts.every((key) {
      final value = data[key];
      return value is num &&
          value.isFinite &&
          value >= 0 &&
          value == value.roundToDouble();
    });
    if (!hasValidCounts) {
      return _adminStatisticsUnavailable();
    }
    late final List<AdminRoleCount> roleDistribution;
    try {
      roleDistribution = buildAdminRoleDistribution(
        Map<String, dynamic>.from(data),
      );
    } on FormatException {
      return _adminStatisticsUnavailable();
    }
    final stats = <String, String>{
      'Total users': '${data['users'] ?? 0}',
      'Patients': '${data['patients'] ?? 0}',
      'ASHA workers': '${data['asha_workers'] ?? 0}',
      'Doctors': '${data['doctors'] ?? 0}',
      'Appointments': '${data['appointments'] ?? 0}',
      'Active accounts': '${data['active_accounts'] ?? 0}',
      'Inactive accounts': '${data['inactive_accounts'] ?? 0}',
      'Eligible doctors': '${data['eligible_doctors'] ?? 0}',
    };
    final activity = data['recent_activity'] is List
        ? data['recent_activity'] as List
        : const <dynamic>[];
    final icons = <String, IconData>{
      'Total users': Icons.groups_2_outlined,
      'Patients': Icons.people_alt_outlined,
      'ASHA workers': Icons.volunteer_activism_outlined,
      'Doctors': Icons.medical_services_outlined,
      'Appointments': Icons.calendar_month_outlined,
      'Active accounts': Icons.verified_user_outlined,
      'Inactive accounts': Icons.person_off_outlined,
      'Eligible doctors': Icons.health_and_safety_outlined,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _overviewHeading('Platform overview',
            'A real-time view of the people and activity across your network.'),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 1050
                ? 4
                : constraints.maxWidth > 620
                    ? 2
                    : 1;
            const spacing = 16.0;
            final cardWidth =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: stats.entries.map((entry) {
                final onTap = switch (entry.key) {
                  'Total users' => () => _openAdminUsers(),
                  'Patients' => () => _openAdminUsers(role: 'PATIENT'),
                  'ASHA workers' => () => _openAdminUsers(role: 'ASHA'),
                  'Doctors' => () => _openAdminUsers(role: 'DOCTOR'),
                  'Active accounts' => () => _openAdminUsers(status: 'ACTIVE'),
                  'Inactive accounts' => () =>
                      _openAdminUsers(status: 'INACTIVE'),
                  _ => null,
                };
                return SizedBox(
                  width: cardWidth,
                  height: 88,
                  child: AdminOverviewMetricCard(
                    label: entry.key,
                    value: entry.value,
                    icon: icons[entry.key] ?? Icons.analytics_outlined,
                    accentColor: AppColors.teal,
                    onTap: onTap,
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 16),
        AdminUserDistributionChart(roles: roleDistribution),
        const SizedBox(height: 16),
        SectionHeading(
          'Recent platform activity',
          action: 'View audit logs',
          onAction: () => widget.onSelectTab('Audit logs'),
        ),
        _adminRecentActivityCard(activity),
        const SizedBox(height: 18),
        Offstage(
          offstage: true,
          child: _adminServiceHealthCard(),
        ),
      ],
    );
  }

  Widget _adminRecentActivityCard(List<dynamic> activity) {
    final events = activity.whereType<Map>().take(10).toList();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        children: [
          ListTile(
            dense: true,
            leading: _iconTile(Icons.history_rounded, AppColors.sage),
            title: const Text(
              'Latest administrative events',
              style: TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              events.isEmpty
                  ? 'No recent activity'
                  : '${events.length} recent event${events.length == 1 ? '' : 's'}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
          const Divider(height: 1),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'No recent activity found.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ),
            )
          else
            for (var index = 0; index < events.length; index++) ...[
              if (index > 0)
                const Divider(height: 1, indent: 16, endIndent: 16),
              Builder(
                builder: (context) {
                  final event = events[index];
                  return ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                    childrenPadding: const EdgeInsets.fromLTRB(48, 0, 16, 12),
                    title: Text(
                      _humanizeAuditAction(event['action']),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      [
                        event['actor_name']?.toString(),
                        event['actor_role']?.toString(),
                        if (event['resource_type'] != null)
                          _pretty(event['resource_type'].toString()),
                        if (event['created_at'] != null)
                          _formatApiDateTime(event['created_at']),
                      ].whereType<String>().join(' · '),
                    ),
                    children: [
                      if (event['resource_id'] != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SelectableText(
                            'Technical target ID: ${event['resource_id']}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
        ],
      ),
    );
  }

  Widget _adminServiceHealthCard() {
    final future = _serviceHealthFuture;
    if (future == null) {
      return const EmptyState(
        title: 'Health check unavailable',
        message: 'No API health request is configured for this workspace.',
      );
    }
    return FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: ListTile(
              leading: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              title: Text('API service health'),
              subtitle: Text('Checking the backend health endpoint…'),
            ),
          );
        }
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(
                Icons.cloud_off_outlined,
                color: AppColors.danger,
              ),
              title: const Text('Health check failed'),
              subtitle: Text(snapshot.error.toString()),
              trailing: IconButton(
                tooltip: 'Retry health check',
                onPressed: _refreshServiceHealth,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
          );
        }
        final status = snapshot.data?['status']?.toString().toLowerCase();
        final isHealthy = status == 'healthy';
        final label =
            status == null || status.isEmpty ? 'Unknown' : _pretty(status);
        return Card(
          child: ListTile(
            leading: Icon(
              isHealthy
                  ? Icons.check_circle_outline_rounded
                  : Icons.warning_amber_rounded,
              color: isHealthy ? AppColors.success : AppColors.warning,
            ),
            title: Text('API service: $label'),
            subtitle: const Text(
              'Current response from the backend /health endpoint.',
            ),
            trailing: IconButton(
              tooltip: 'Refresh health check',
              onPressed: _refreshServiceHealth,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        );
      },
    );
  }

  Widget _adminStatisticsUnavailable() => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppColors.warning,
                size: 28,
              ),
              const SizedBox(height: 10),
              const Text(
                'Dashboard data unavailable',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'The statistics response is incomplete or inconsistent. Refresh to try again.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh dashboard'),
              ),
            ],
          ),
        ),
      );

  Widget _renderDoctorAccess(dynamic data) {
    final allGrants = data is List ? data : const <dynamic>[];
    final searchedGrants = _filterBySearch(
      allGrants,
      const ['patient_code', 'doctor_code', 'doctor_name'],
    );
    final grants = searchedGrants.where((value) {
      if (value is! Map) return false;
      final selected = _doctorAccessStatusFilter;
      final statusMatches = selected == null ||
          selected == 'ALL' ||
          _doctorGrantStatus(Map<String, dynamic>.from(value)).toUpperCase() ==
              selected;
      return statusMatches &&
          _isWithinDateRange(value['created_at'], _doctorAccessDateRange);
    }).toList();
    final activeCount = allGrants
        .where((value) =>
            value is Map &&
            _doctorGrantStatus(Map<String, dynamic>.from(value)) == 'Active')
        .length;
    final expiredCount = allGrants
        .where((value) =>
            value is Map &&
            _doctorGrantStatus(Map<String, dynamic>.from(value)) == 'Expired')
        .length;
    final revokedCount = allGrants
        .where((value) =>
            value is Map &&
            _doctorGrantStatus(Map<String, dynamic>.from(value)) == 'Revoked')
        .length;
    final columns = MediaQuery.sizeOf(context).width > 1050
        ? 4
        : MediaQuery.sizeOf(context).width > 600
            ? 2
            : 1;
    final summary = GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: columns == 1 ? 2.4 : 1.8,
      children: [
        _statCard(
          'Grants returned',
          '${allGrants.length}',
          Icons.lock_outline_rounded,
          color: AppColors.teal,
        ),
        _statCard(
          'Active',
          '$activeCount',
          Icons.verified_user_outlined,
          color: AppColors.success,
        ),
        _statCard(
          'Expired',
          '$expiredCount',
          Icons.schedule_outlined,
          color: AppColors.warning,
        ),
        _statCard(
          'Revoked',
          '$revokedCount',
          Icons.lock_open_outlined,
          color: AppColors.muted,
        ),
      ],
    );
    if (grants.isEmpty) {
      final hasFilters = _workspaceSearchTerm.isNotEmpty ||
          (_doctorAccessStatusFilter != null &&
              _doctorAccessStatusFilter != 'ALL') ||
          _doctorAccessDateRange != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _overviewHeading(
            'Access grant summary',
            'Counts use up to 200 grant records returned by the backend.',
          ),
          const SizedBox(height: 12),
          summary,
          const SizedBox(height: 12),
          EmptyState(
            icon: Icons.lock_outline_rounded,
            title: hasFilters
                ? 'No matching access grants'
                : 'No access grants yet',
            message: hasFilters
                ? 'Try different search terms, status, or date filters.'
                : 'Grant a doctor access to a patient after the required consent is active.',
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _overviewHeading(
          'Access grant summary',
          'Counts use up to 200 grant records returned by the backend.',
        ),
        const SizedBox(height: 12),
        summary,
        const SizedBox(height: 12),
        ...grants.map((value) {
          final grant = value is Map ? value : <dynamic, dynamic>{};
          final expiry = grant['expires_at']?.toString();
          final revoked = grant['revoked_at'] != null;
          final state = _doctorGrantStatus(Map<String, dynamic>.from(grant));
          return Card(
            child: ExpansionTile(
              title: Text(
                '${grant['doctor_name'] ?? 'Doctor'} · ${grant['patient_code'] ?? 'Patient'}',
              ),
              subtitle: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusPill(state),
                  if (grant['doctor_code'] != null)
                    Text(grant['doctor_code'].toString()),
                ],
              ),
              children: [
                ListTile(
                  title: const Text('Granted'),
                  subtitle: Text(grant['created_at'] == null
                      ? 'Date unavailable'
                      : _formatApiDateTime(grant['created_at'])),
                ),
                ListTile(
                  title: const Text('Expires'),
                  subtitle: Text(expiry == null
                      ? 'No expiry'
                      : _formatApiDateTime(expiry)),
                ),
                if (revoked)
                  ListTile(
                    title: const Text('Revoked'),
                    subtitle: Text(_formatApiDateTime(grant['revoked_at'])),
                  ),
                if (grant['patient_id'] != null || grant['doctor_id'] != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SelectableText(
                      [
                        if (grant['patient_id'] != null)
                          'Patient ID: ${grant['patient_id']}',
                        if (grant['doctor_id'] != null)
                          'Doctor ID: ${grant['doctor_id']}',
                      ].join('\n'),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                if (!revoked)
                  TextButton(
                    onPressed:
                        _busyGrantActions.contains(grant['id']?.toString())
                            ? null
                            : () => revokeDoctorAccess(
                                  Map<String, dynamic>.from(grant),
                                ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: _busyGrantActions.contains(grant['id']?.toString())
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Revoke access'),
                  ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _renderAuditLogs(dynamic data) {
    final allLogs = data is List ? data : const <dynamic>[];
    final searchedLogs = _filterBySearch(allLogs, const [
      'action',
      'actor_name',
      'actor_role',
      'resource_type',
      'resource_id',
    ]);
    final logs = searchedLogs.where((value) {
      if (value is! Map) return false;
      final action = _auditActionFilter;
      final actor = _auditActorFilter;
      return (action == null || value['action']?.toString() == action) &&
          (actor == null || value['actor_id']?.toString() == actor) &&
          _isWithinDateRange(value['created_at'], _auditDateRange);
    }).toList();
    if (logs.isEmpty) {
      final hasFilters = _workspaceSearchTerm.isNotEmpty ||
          _auditActionFilter != null ||
          _auditActorFilter != null ||
          _auditDateRange != null;
      return EmptyState(
        icon: Icons.fact_check_outlined,
        title: hasFilters ? 'No matching audit activity' : 'No audit activity',
        message: hasFilters
            ? 'Try another search term, action, user, or date range.'
            : 'Administrative events will appear here when recorded.',
      );
    }
    if (MediaQuery.sizeOf(context).width >= 850) {
      return AdminAuditTable(
        logs: logs
            .whereType<Map>()
            .map((log) => Map<String, dynamic>.from(log))
            .toList(),
      );
    }
    return Column(
      children: logs.map((value) {
        final log = value is Map ? value : <dynamic, dynamic>{};
        return Card(
          child: ExpansionTile(
            leading: const Icon(Icons.fact_check_outlined),
            title: Text(_humanizeAuditAction(log['action'])),
            subtitle: Text([
              if (log['actor_name'] != null)
                '${log['actor_name']} · ${log['actor_role'] ?? 'Role unavailable'}',
              if (log['created_at'] != null)
                _formatApiDateTime(log['created_at']),
            ].join(' · ')),
            children: [
              ListTile(
                title: const Text('Target'),
                subtitle: Text([
                  if (log['resource_type'] != null)
                    _pretty(log['resource_type'].toString()),
                  if (log['resource_id'] != null)
                    'Technical ID: ${log['resource_id']}',
                ].join(' · ').isEmpty
                    ? 'Target unavailable'
                    : [
                        if (log['resource_type'] != null)
                          _pretty(log['resource_type'].toString()),
                        if (log['resource_id'] != null)
                          'Technical ID: ${log['resource_id']}',
                      ].join(' · ')),
              ),
              if (log['actor_id'] != null)
                ListTile(
                  title: const Text('Actor ID'),
                  subtitle: SelectableText(log['actor_id'].toString()),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _renderDoctorOverview(dynamic data) {
    if (data is! Map) return _renderData(data);
    final profile = data['profile'];
    final profileMap = profile is Map ? Map<String, dynamic>.from(profile) : {};
    final now = DateTime.now();
    final appointments = data['appointments'] is List
        ? data['appointments'] as List
        : const <dynamic>[];
    final todayAppointments = appointments.where((value) {
      if (value is! Map) return false;
      final scheduledAt =
          DateTime.tryParse(value['scheduled_at']?.toString() ?? '');
      return scheduledAt != null &&
          scheduledAt.year == now.year &&
          scheduledAt.month == now.month &&
          scheduledAt.day == now.day &&
          value['status'] != 'CANCELLED';
    }).toList();
    final followUps = data['follow_ups'] is List
        ? data['follow_ups'] as List
        : const <dynamic>[];
    final activeFollowUps = followUps
        .where((value) =>
            value is Map &&
            ['PENDING', 'OVERDUE'].contains(
              _followUpDisplayStatus(Map<String, dynamic>.from(value)),
            ))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _overviewHeading('Clinical care at a glance',
            'Review today’s schedule and follow-up priorities.'),
        const SizedBox(height: 16),
        statPair(
          _statCard(
              'Authorized patients',
              '${data['authorized_patient_count'] ?? 0}',
              Icons.personal_injury_outlined,
              color: AppColors.teal),
          _statCard(
              "Today's appointments",
              '${data['today_appointment_count'] ?? 0}',
              Icons.calendar_month_outlined,
              color: AppColors.blue),
        ),
        const SizedBox(height: 14),
        statPair(
          _statCard(
            'Pending appointments',
            '${data['pending_appointment_count'] ?? 0}',
            Icons.pending_actions_outlined,
            color: AppColors.amber,
          ),
          _statCard(
            'Pending follow-ups',
            '${data['pending_follow_up_count'] ?? 0}',
            Icons.event_note_outlined,
            color: AppColors.warning,
          ),
        ),
        const SizedBox(height: 14),
        _careTeamConditionPrompt(),
        const SizedBox(height: 16),
        _overviewCareList(
          title: "Today's appointments",
          items: todayAppointments,
          emptyText: 'No appointments are scheduled for today.',
          appointmentList: true,
        ),
        const SizedBox(height: 12),
        _overviewCareList(
          title: 'Follow-up priorities',
          items: activeFollowUps,
          emptyText: 'No pending or overdue follow-ups.',
        ),
        if (profileMap.isNotEmpty) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  _iconTile(Icons.badge_outlined, AppColors.blue),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profileMap['full_name']?.toString() ??
                              'Doctor profile',
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            profileMap['phone'],
                            profileMap['role'],
                          ]
                              .where((value) =>
                                  value != null && value.toString().isNotEmpty)
                              .join(' · '),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _renderPatientOverview(dynamic data) {
    if (data is! Map) return _renderData(data);
    final latestVitals = data['latest_vitals'];
    final upcoming = data['upcoming_appointments'] is List
        ? data['upcoming_appointments'] as List
        : const <dynamic>[];
    final followUps = data['follow_ups'] is List
        ? (data['follow_ups'] as List)
            .where((value) =>
                value is Map &&
                _followUpDisplayStatus(Map<String, dynamic>.from(value)) ==
                    'PENDING')
            .toList()
        : const <dynamic>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _overviewHeading('Your health at a glance',
            'Keep your care details, appointments and health updates close.'),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                _iconTile(Icons.badge_outlined, AppColors.teal),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_t('Your patient profile'),
                          style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(
                        '${_t('Patient ID')}  ·  ${data['patient_code'] ?? _t('Unavailable')}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_t('Account status')}  ·  ${_t((data['account_status'] ?? 'Unavailable').toString())}',
                        style: const TextStyle(
                            color: AppColors.tealDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _patientVitalsSummary(latestVitals),
        const SizedBox(height: 14),
        PatientConditionStatementsSection(
          patientId: data['patient_id']?.toString() ?? '',
          statements:
              data['condition_statements'] as List? ?? const <dynamic>[],
          isPatient: true,
          uiLanguageCode: widget.languageCode,
        ),
        const SizedBox(height: 14),
        _patientSectionPreview(
          _t('Upcoming appointments'),
          upcoming,
          emptyText: _t('No upcoming appointments.'),
        ),
        const SizedBox(height: 14),
        _patientSectionPreview(
          _t('Upcoming follow-ups'),
          followUps,
          emptyText: _t('No upcoming follow-ups.'),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => widget.onSelectTab('Records'),
              icon: const Icon(Icons.folder_outlined),
              label: Text(_t('Health records')),
            ),
            OutlinedButton.icon(
              onPressed: () => widget.onSelectTab('Prescriptions'),
              icon: const Icon(Icons.medication_outlined),
              label: Text(_t('Prescriptions')),
            ),
            OutlinedButton.icon(
              onPressed: () => widget.onSelectTab('Timeline'),
              icon: const Icon(Icons.timeline_rounded),
              label: Text(_t('Timeline')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _renderPatientNotifications(data['notifications']),
      ],
    );
  }

  Widget _overviewCareList({
    required String title,
    required List<dynamic> items,
    required String emptyText,
    bool appointmentList = false,
  }) {
    final visible = items.take(5).toList();
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              '$title (${items.length})',
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                emptyText,
                style: const TextStyle(color: AppColors.muted),
              ),
            )
          else
            for (final value in visible)
              if (value is Map)
                ListTile(
                  leading: Icon(
                    appointmentList
                        ? Icons.calendar_month_outlined
                        : Icons.event_available_outlined,
                    color: AppColors.teal,
                  ),
                  title: Text(
                    appointmentList
                        ? ((value['patient'] is Map
                                    ? value['patient']['full_name']
                                    : null) ??
                                value['patient_name'] ??
                                value['reason'] ??
                                'Appointment')
                            .toString()
                        : (value['patient_name'] ??
                                value['reason'] ??
                                'Follow-up')
                            .toString(),
                  ),
                  subtitle: Text([
                    if (value[appointmentList ? 'scheduled_at' : 'due_at'] !=
                        null)
                      _formatApiDateTime(
                        value[appointmentList ? 'scheduled_at' : 'due_at'],
                      ),
                    if (value['reason'] != null && appointmentList)
                      value['reason'].toString(),
                    if (!appointmentList)
                      _pretty(_followUpDisplayStatus(
                        Map<String, dynamic>.from(value),
                      )),
                  ].join(' · ')),
                  trailing: !appointmentList
                      ? StatusPill(_followUpDisplayStatus(
                          Map<String, dynamic>.from(value),
                        ))
                      : null,
                ),
        ],
      ),
    );
  }

  Widget _careTeamConditionPrompt() => Card(
        child: ListTile(
          leading: _iconTile(Icons.record_voice_over_outlined, AppColors.teal),
          title: const Text(
            'Patient-described conditions',
            style: TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: const Text(
            'Open a patient health record to read their description and translations.',
          ),
          trailing: TextButton(
            onPressed: widget.onOpenPatients,
            child: const Text('Open patients'),
          ),
        ),
      );

  Widget _renderPatientNotifications(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    final unread = values
        .where((value) => value is Map && value['is_read'] != true)
        .length;
    return Card(
      child: ExpansionTile(
        title: Text(
            '${_t('Notifications')}${unread == 0 ? '' : ' · $unread ${_t('unread')}'}'),
        children: values.isEmpty
            ? [ListTile(title: Text(_t('No notifications found.')))]
            : values.take(5).map((value) {
                final map =
                    value is Map ? Map<String, dynamic>.from(value) : {};
                final id = map['id']?.toString();
                final isRead = map['is_read'] == true;
                return ListTile(
                  title: Text(map['title']?.toString() ?? _t('Notification')),
                  subtitle: Text(map['body']?.toString() ?? ''),
                  trailing: isRead || id == null
                      ? const Icon(Icons.done, size: 18)
                      : TextButton(
                          onPressed: () => _markNotificationRead(id),
                          child: Text(_t('Mark read'))),
                );
              }).toList(),
      ),
    );
  }

  Widget _renderPatientTimeline(dynamic data) {
    if (data is! Map) return _renderData(data);
    final entries = buildPatientTimeline(
      appointments: data['appointments'],
      followUps: data['follow_ups'],
      consultations: data['consultations'],
      prescriptions: data['prescriptions'],
      reports: data['reports'],
      vitals: data['vitals'],
      conditionStatements: data['condition_statements'],
    );
    return PatientTimeline(entries: entries, translate: _t);
  }

  Widget _renderProfile(dynamic data) {
    if (data is! Map) {
      return const EmptyState(
        icon: Icons.person_outline_rounded,
        title: 'Profile unavailable',
        message: 'Your account details could not be loaded.',
      );
    }
    final profile = Map<String, dynamic>.from(data);
    final name =
        (profile['full_name'] ?? widget.user['full_name'] ?? 'Account holder')
            .toString()
            .trim();
    final role = widget.role == 'ADMIN'
        ? 'Administrator'
        : widget.role == 'ASHA'
            ? 'ASHA worker'
            : widget.role == 'DOCTOR'
                ? 'Doctor'
                : 'Patient';
    final accountStatus = profile['account_status'] ??
        profile['activation_status'] ??
        (profile['is_active'] is bool
            ? profile['is_active'] == true
                ? 'Active'
                : 'Inactive'
            : null);
    final preferredLanguage = widget.role == 'PATIENT'
        ? switch (widget.languageCode) {
            'hi' => 'Hindi',
            'ta' => 'Tamil',
            _ => 'English',
          }
        : profile['preferred_language']?.toString();
    final excludedKeys = {
      'full_name',
      'role',
      'is_active',
      'account_status',
      'activation_status',
      'activation_complete',
      'preferred_language',
      'asha_worker',
      'id',
      'user_id',
      'patient_id',
      'doctor_id',
      'asha_worker_id',
    };
    final detailEntries = profile.entries.where((entry) {
      final key = entry.key.toLowerCase();
      return entry.value != null &&
          !excludedKeys.contains(entry.key) &&
          !isInternalIdentifier(entry.key) &&
          !key.contains('token') &&
          !key.contains('password');
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.mint,
                  child: Text(
                    name.isEmpty ? 'U' : name[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.tealDark,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(role),
                          if (accountStatus != null)
                            StatusPill(accountStatus.toString()),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Text(
                      'Account information',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.role == 'ADMIN' && profile['id'] != null)
                      TextButton.icon(
                        onPressed: () => _editAdminUser(profile),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit profile'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final entry in detailEntries)
                  InfoRow(
                    _pretty(entry.key),
                    displayValue(entry.key, entry.value),
                  ),
                if (preferredLanguage != null)
                  InfoRow('Preferred language', preferredLanguage),
                if (profile['asha_worker'] is Map)
                  InfoRow(
                    'ASHA worker',
                    (profile['asha_worker'] as Map)['full_name']?.toString() ??
                        'Unavailable',
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline_rounded),
            title: const Text('Change password'),
            subtitle: const Text(
              'Use the secure password reset flow to set a new password.',
            ),
            trailing: TextButton(
              onPressed: () => Navigator.pushNamed(context, '/forgot-password'),
              child: const Text('Change password'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _markNotificationRead(String notificationId) async {
    try {
      final path = widget.role == 'ASHA'
          ? '/asha/notifications/$notificationId/read'
          : '/patients/me/notifications/$notificationId/read';
      await ApiClient.instance.patch(path);
      _notice('Notification marked as read.');
      await _refresh();
      widget.onNotificationsChanged();
    } catch (e) {
      _notice(e.toString());
    }
  }

  Future<void> _markPatientMessageRead(String messageId) async {
    try {
      await ApiClient.instance.patch('/patients/me/messages/$messageId/read');
      await _refresh();
    } catch (e) {
      _notice(e.toString());
    }
  }

  Future<void> _markAshaMessageRead(String messageId) async {
    try {
      await ApiClient.instance.patch('/asha/messages/$messageId/read');
      await _refresh();
    } catch (e) {
      _notice(e.toString());
    }
  }

  Future<void> _replyToAsha() async {
    final controller = TextEditingController();
    final ok = await formDialog(
      'Reply to your ASHA worker',
      [controller],
      ['Message'],
      'Send reply',
    );
    if (ok) {
      try {
        await ApiClient.instance.post('/patients/me/messages',
            body: {'body': controller.text.trim()});
        _notice('Reply sent.');
        await _refresh();
      } catch (e) {
        _notice(e.toString());
      }
    }
    controller.dispose();
  }

  Future<void> _updateFollowUpStatus(String id, String status) async {
    try {
      await ApiClient.instance
          .patch('/doctors/follow-ups/$id/status', body: {'status': status});
      _notice('Follow-up updated.');
      await _refresh();
    } catch (e) {
      _notice(e.toString());
    }
  }

  Future<void> _updateFollowUpCoordination(String id, String status) async {
    final note = TextEditingController();
    final ok = await formDialog(
      'Update follow-up coordination',
      [note],
      ['Coordination note (optional)'],
      'Save',
    );
    if (ok) {
      try {
        await ApiClient.instance.patch(
          '/asha/follow-ups/$id/coordination',
          body: {
            'status': status,
            'note': note.text.trim().isEmpty ? null : note.text.trim(),
          },
        );
        _notice('Coordination status updated.');
        await _refresh();
      } catch (e) {
        _notice(e.toString());
      }
    }
    note.dispose();
  }

  Widget _patientVitalsSummary(dynamic value) {
    if (value is! Map || value.isEmpty) {
      return Card(
          child: ListTile(
              leading: const Icon(Icons.monitor_heart_outlined),
              title: Text(_t('Latest vitals')),
              subtitle: Text(_t('No vitals have been recorded yet.'))));
    }
    final labels = <String, String>{
      'temperature_c': _t('Temperature (°C)'),
      'pulse_rate': _t('Pulse (bpm)'),
      'systolic_bp': _t('Systolic BP (mmHg)'),
      'diastolic_bp': _t('Diastolic BP (mmHg)'),
      'respiratory_rate': _t('Respiratory rate (/min)'),
      'oxygen_saturation': _t('Oxygen saturation (%)'),
      'blood_sugar_mg_dl': _t('Blood sugar (mg/dL)'),
      'weight_kg': _t('Weight (kg)'),
    };
    final readings = labels.entries
        .where((entry) => value[entry.key] != null)
        .map((entry) => '${entry.value}: ${value[entry.key]}')
        .join(' · ');
    return Card(
        child: ListTile(
            leading: const Icon(Icons.monitor_heart_outlined),
            title: Text(_t('Latest vitals')),
            subtitle: Text(
                readings.isEmpty ? _t('No measurements recorded.') : readings),
            trailing: value['recorded_at'] == null
                ? null
                : Text(_formatApiDate(value['recorded_at']))));
  }

  Widget _patientSectionPreview(String title, List values,
      {required String emptyText}) {
    if (values.isEmpty) {
      return Card(
          child: ListTile(title: Text(title), subtitle: Text(emptyText)));
    }
    return Card(
      child: ExpansionTile(
        title: Text('$title (${values.length})'),
        children: values.take(3).map((value) {
          final map = value is Map ? value : <dynamic, dynamic>{};
          final doctor = map['doctor'];
          final doctorName = doctor is Map ? doctor['full_name'] : null;
          final asha = map['asha_worker'];
          return ListTile(
            title: Text(doctorName?.toString() ?? _t('Appointment')),
            subtitle: Text([
              map['scheduled_at'] == null
                  ? null
                  : _formatApiDate(map['scheduled_at']),
              if (doctor is Map && doctor['specialization'] != null)
                doctor['specialization'].toString(),
              if (doctor is Map && doctor['facility_name'] != null)
                doctor['facility_name'].toString(),
              if (map['reason'] != null) '${_t('Purpose')}: ${map['reason']}',
              if (asha is Map && asha['full_name'] != null)
                '${_t('Arranged by')} ${asha['full_name']}',
              map['status']?.toString(),
            ].whereType<String>().join(' · ')),
          );
        }).toList(),
      ),
    );
  }

  Widget _renderPatientAppointments(dynamic data) {
    final allValues = data is List ? data : const <dynamic>[];
    final values = _filterBySearch(
      allValues,
      const ['reason', 'status', 'scheduled_at'],
    );
    if (values.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_outlined,
        title: _workspaceSearchTerm.isEmpty
            ? _t('No appointments found.')
            : _t('No matching appointments'),
        message: _workspaceSearchTerm.isEmpty
            ? _t('Your appointments will appear here when available.')
            : _t('Try a different search term.'),
      );
    }
    return Column(
        children: values.map((value) {
      final map = value is Map ? value : <dynamic, dynamic>{};
      final doctor = map['doctor'];
      final doctorName = doctor is Map ? doctor['full_name'] : null;
      final asha = map['asha_worker'];
      final patientReport = map['patient_reported_attendance'];
      final facilityReport = map['facility_attendance'];
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(doctorName?.toString() ?? _t('Appointment')),
                subtitle: Text([
                  map['scheduled_at'] == null
                      ? null
                      : _formatApiDate(map['scheduled_at']),
                  if (map['scheduled_end_at'] != null)
                    '${_t('Until')} ${_formatApiDate(map['scheduled_end_at'])}',
                  if (doctor is Map && doctor['specialization'] != null)
                    doctor['specialization'].toString(),
                  if (doctor is Map && doctor['facility_name'] != null)
                    doctor['facility_name'].toString(),
                  if (doctor is Map && doctor['facility_address'] != null)
                    doctor['facility_address'].toString(),
                  map['reason']?.toString(),
                  if (asha is Map && asha['full_name'] != null)
                    '${_t('Arranged by')} ${asha['full_name']}',
                  if (patientReport is Map)
                    '${_t('You reported')}: ${_t(patientReport['attended'] == true ? 'attended' : 'missed')}',
                  if (facilityReport is Map)
                    '${_t('Facility confirmed')}: ${_t(facilityReport['status'].toString())}',
                ].whereType<String>().where((v) => v.isNotEmpty).join('\n')),
                isThreeLine: true,
                trailing: map['status'] == null
                    ? null
                    : StatusPill(map['status'].toString()),
              ),
              if (patientReport == null && map['status'] != 'CANCELLED')
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () =>
                          reportPatientAttendance(map['id'].toString(), true),
                      child: Text(_t('I attended')),
                    ),
                    TextButton(
                      onPressed: () =>
                          reportPatientAttendance(map['id'].toString(), false),
                      child: Text(_t('I missed it')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    }).toList());
  }

  Widget _renderAshaAppointments(dynamic data) {
    final allAppointments = data is List ? data : const <dynamic>[];
    final appointments = _filterBySearch(allAppointments, const [
      'patient_name',
      'patient.full_name',
      'patient_code',
      'reason',
      'status',
      'scheduled_at',
    ]);
    if (appointments.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_outlined,
        title: _workspaceSearchTerm.isEmpty
            ? 'No appointments found'
            : 'No matching appointments',
        message: _workspaceSearchTerm.isEmpty
            ? 'Appointments for your assigned patients will appear here.'
            : 'Try a different patient, date or status.',
      );
    }
    return Column(
      children: appointments.map((value) {
        final item = value is Map ? Map<String, dynamic>.from(value) : {};
        final patient = item['patient'] is Map
            ? Map<String, dynamic>.from(item['patient'] as Map)
            : <String, dynamic>{};
        return Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.calendar_month_outlined),
                title: Text(
                  (item['patient_name'] ??
                          patient['full_name'] ??
                          item['patient_code'] ??
                          'Appointment')
                      .toString(),
                ),
                subtitle: Text([
                  if (item['scheduled_at'] != null)
                    _formatApiDateTime(item['scheduled_at']),
                  if (item['reason'] != null) item['reason'].toString(),
                  if (item['patient_code'] != null)
                    'Patient ID ${item['patient_code']}',
                ].join('\n')),
                trailing: item['status'] == null
                    ? null
                    : StatusPill(item['status'].toString()),
              ),
              if (item['patient_id'] != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => viewPatientTimeline(
                      item['patient_id'].toString(),
                      patientName:
                          (item['patient_name'] ?? patient['full_name'])
                              ?.toString(),
                    ),
                    icon: const Icon(Icons.timeline_rounded),
                    label: const Text('Patient timeline'),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _renderDoctorAppointments(dynamic data) {
    final allAppointments = data is List ? data : const <dynamic>[];
    final appointments = _filterBySearch(allAppointments, const [
      'patient.full_name',
      'patient.patient_code',
      'patient.phone',
      'reason',
      'status',
      'scheduled_at',
    ]);
    if (appointments.isEmpty) {
      return EmptyState(
        icon: Icons.calendar_month_outlined,
        title: _workspaceSearchTerm.isEmpty
            ? 'No appointments found'
            : 'No matching appointments',
        message: _workspaceSearchTerm.isEmpty
            ? 'Your appointments will appear here when available.'
            : 'Try a different patient, date or status.',
      );
    }
    return Column(
      children: appointments.map((value) {
        final item = value is Map
            ? Map<String, dynamic>.from(value)
            : <String, dynamic>{};
        final patient = item['patient'] is Map
            ? Map<String, dynamic>.from(item['patient'] as Map)
            : <String, dynamic>{};
        final asha = item['asha_worker'] is Map
            ? Map<String, dynamic>.from(item['asha_worker'] as Map)
            : <String, dynamic>{};
        final demographics = [
          if (patient['patient_code'] != null)
            'Patient ID ${patient['patient_code']}',
          if (patient['age'] != null) 'Age ${patient['age']}',
          if (patient['gender'] != null) patient['gender'].toString(),
        ].join(' · ');
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const Icon(Icons.calendar_month_outlined),
                  title: Text(
                    patient['full_name']?.toString() ?? 'Appointment',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text([
                    demographics,
                    if (item['scheduled_at'] != null)
                      _formatApiDate(item['scheduled_at']),
                    if (item['scheduled_end_at'] != null)
                      'Until ${_formatApiDate(item['scheduled_end_at'])}',
                    if (item['reason'] != null) 'Purpose: ${item['reason']}',
                    if (asha['full_name'] != null)
                      'Arranged by ${asha['full_name']}',
                    if (patient['phone'] != null) 'Contact ${patient['phone']}',
                  ].where((part) => part.isNotEmpty).join('\n')),
                  isThreeLine: true,
                  trailing: item['status'] == null
                      ? null
                      : StatusPill(item['status'].toString()),
                ),
                doctorActions(item),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _renderPatientPrescriptions(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    if (values.isEmpty) {
      return Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_t('No finalized prescriptions found.')));
    }
    return Column(
        children: values.map((value) {
      final map = value is Map ? value : <dynamic, dynamic>{};
      final doctor = map['doctor'];
      final items =
          map['items'] is List ? map['items'] as List : const <dynamic>[];
      return Card(
        child: ExpansionTile(
          title: Text(doctor is Map
              ? 'Dr. ${doctor['full_name'] ?? 'Unknown'}'
              : _t('Prescription')),
          subtitle: Text([
            _t('Finalized'),
            map['finalized_at'] == null
                ? null
                : _formatApiDate(map['finalized_at']),
          ].whereType<String>().join(' · ')),
          children: items.isEmpty
              ? [ListTile(title: Text(_t('No prescription items found.')))]
              : items.map((item) {
                  final itemMap = item is Map ? item : <dynamic, dynamic>{};
                  return ListTile(
                    title: Text(
                        itemMap['medicine_name']?.toString() ?? _t('Medicine')),
                    subtitle: Text([
                      itemMap['dosage']?.toString(),
                      itemMap['frequency']?.toString(),
                      itemMap['duration']?.toString(),
                      itemMap['instructions']?.toString(),
                    ]
                        .whereType<String>()
                        .where((v) => v.isNotEmpty)
                        .join(' · ')),
                  );
                }).toList(),
        ),
      );
    }).toList());
  }

  Widget _renderPatientTreatmentHistory(dynamic data) {
    if (data is! Map) return _renderData(data);
    return Column(
      children: [
        _patientHistoryList(_t('Vitals'), data['vitals']),
        _patientHistoryList(_t('Medical history'), data['medical_history']),
        _patientHistoryList(_t('Allergies'), data['allergies']),
        _patientHistoryList(_t('Medications'), data['medications']),
        _patientHistoryList(_t('Consultations'), data['consultations']),
        _patientHistoryList(
            _t('Finalized prescriptions'), data['prescriptions']),
        _patientHistoryList(_t('Follow-ups'), data['follow_ups']),
      ],
    );
  }

  Widget _patientHistoryList(String title, dynamic values) {
    final list = values is List ? values : const <dynamic>[];
    return Card(
      child: ExpansionTile(
        title: Text('$title (${list.length})'),
        children: list.isEmpty
            ? [ListTile(title: Text(_t('No records found.')))]
            : list
                .map((value) => ListTile(
                      title: Text(title == 'Consultations'
                          ? (value is Map
                              ? value['diagnosis']?.toString() ?? title
                              : title)
                          : title),
                      subtitle: Text(value is Map
                          ? value.entries
                              .where((entry) => entry.value != null)
                              .map((entry) =>
                                  '${_pretty(entry.key.toString())}: ${entry.value}')
                              .join(' · ')
                          : value.toString()),
                    ))
                .toList(),
      ),
    );
  }

  Widget _renderPatientReports(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    if (values.isEmpty) {
      return Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_t('No medical reports found.')));
    }
    return Column(
        children: values.map((value) {
      final map = value is Map ? Map<String, dynamic>.from(value) : {};
      return Card(
        child: ListTile(
          leading: const Icon(Icons.description_outlined),
          title: Text(map['file_name']?.toString() ?? _t('Medical report')),
          subtitle: Text([
            map['report_type']?.toString() ?? map['content_type']?.toString(),
            map['created_at'] == null
                ? null
                : _formatApiDate(map['created_at']),
          ].whereType<String>().join(' · ')),
          trailing: map['id'] == null || map['patient_id'] == null
              ? null
              : IconButton(
                  tooltip: _t('Retrieve securely'),
                  icon: const Icon(Icons.download_outlined),
                  onPressed: () => _retrievePatientReport(
                        map['patient_id'].toString(),
                        map['id'].toString(),
                        map['file_name']?.toString() ?? 'medical-report',
                      )),
        ),
      );
    }).toList());
  }

  Widget _renderDoctorFollowUps(dynamic data) {
    final allValues = data is List ? data : const <dynamic>[];
    final values = _filterBySearch(
      allValues,
      const ['patient_name', 'patient_code', 'reason', 'display_status'],
    );
    if (values.isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: _workspaceSearchTerm.isEmpty
            ? 'No follow-ups scheduled'
            : 'No matching follow-ups',
        message: _workspaceSearchTerm.isEmpty
            ? 'Scheduled care follow-ups will appear here.'
            : 'Try a different patient or status.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _followUpGroup('Pending', _followUpsWithStatus(values, 'PENDING')),
        _followUpGroup('Overdue', _followUpsWithStatus(values, 'OVERDUE')),
        _followUpGroup('Completed', _followUpsWithStatus(values, 'COMPLETED')),
        _followUpGroup('Cancelled', _followUpsWithStatus(values, 'CANCELLED')),
      ],
    );
  }

  Widget _followUpGroup(String title, List values) => ExpansionTile(
        initiallyExpanded: title == 'Pending' || title == 'Overdue',
        title: Text('$title (${values.length})'),
        children: values.isEmpty
            ? [const ListTile(title: Text('No follow-ups.'))]
            : values.map((value) {
                final item = Map<String, dynamic>.from(value as Map);
                final isOpen = item['status'] == 'OPEN';
                final dueAt = _followUpDateTime(item['due_at']);
                final status = _followUpDisplayStatus(item);
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item['patient_name']?.toString() ??
                                    item['patient_code']?.toString() ??
                                    'Patient',
                                style: const TextStyle(
                                  color: AppColors.navy,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            StatusPill(status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text([
                          if (dueAt != null)
                            '${formatFollowUpDay(dueAt)} · ${formatTime(dueAt)}',
                          if ((item['reason']?.toString() ?? '').isNotEmpty)
                            item['reason'].toString(),
                          if ((item['instructions']?.toString() ?? '')
                              .isNotEmpty)
                            'Instructions: ${item['instructions']}',
                          if (item['coordination_status'] != null)
                            'ASHA coordination: ${item['coordination_status']}',
                        ].join('\n')),
                        if (widget.role == 'DOCTOR' && isOpen)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _updateFollowUpStatus(
                                item['id'].toString(),
                                'COMPLETED',
                              ),
                              icon: const Icon(Icons.task_alt),
                              label: const Text('Complete follow-up'),
                            ),
                          ),
                        if (widget.role == 'ASHA' &&
                            item['status'] != 'CANCELLED')
                          Align(
                            alignment: Alignment.centerRight,
                            child: PopupMenuButton<String>(
                              tooltip: 'Update coordination',
                              onSelected: (value) =>
                                  _updateFollowUpCoordination(
                                item['id'].toString(),
                                value,
                              ),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'CONTACTED',
                                  child: Text('Mark contacted'),
                                ),
                                PopupMenuItem(
                                  value: 'COMPLETED',
                                  child: Text('Complete coordination'),
                                ),
                                PopupMenuItem(
                                  value: 'UNABLE_TO_REACH',
                                  child: Text('Unable to reach'),
                                ),
                              ],
                              child: TextButton.icon(
                                onPressed: null,
                                icon: const Icon(Icons.more_horiz_rounded),
                                label: const Text('Coordination'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
      );

  Widget _renderAshaFollowUps(dynamic data) {
    final allValues = data is List ? data : const <dynamic>[];
    final values = _filterBySearch(
      allValues,
      const ['patient_name', 'patient_code', 'reason', 'display_status'],
    );
    if (values.isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: _workspaceSearchTerm.isEmpty
            ? 'No follow-ups yet'
            : 'No matching follow-ups',
        message: _workspaceSearchTerm.isEmpty
            ? 'Follow-ups for your assigned patients will appear here.'
            : 'Try a different patient or status.',
      );
    }
    return Column(
      children: [
        _followUpGroup('Pending', _followUpsWithStatus(values, 'PENDING')),
        _followUpGroup('Overdue', _followUpsWithStatus(values, 'OVERDUE')),
        _followUpGroup('Completed', _followUpsWithStatus(values, 'COMPLETED')),
        _followUpGroup('Cancelled', _followUpsWithStatus(values, 'CANCELLED')),
      ],
    );
  }

  Widget _renderPatientFollowUps(dynamic data) {
    final allValues = data is List ? data : const <dynamic>[];
    final values = _filterBySearch(
      allValues,
      const ['reason', 'display_status', 'due_at'],
    );
    if (values.isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: _t(_workspaceSearchTerm.isEmpty
            ? 'No follow-ups found'
            : 'No matching follow-ups'),
        message: _t(_workspaceSearchTerm.isEmpty
            ? 'Your follow-up history will appear here when available.'
            : 'Try a different search term.'),
      );
    }
    return Column(
      children: [
        _followUpGroup('Pending', _followUpsWithStatus(values, 'PENDING')),
        _followUpGroup('Overdue', _followUpsWithStatus(values, 'OVERDUE')),
        _followUpGroup('Completed', _followUpsWithStatus(values, 'COMPLETED')),
        _followUpGroup('Cancelled', _followUpsWithStatus(values, 'CANCELLED')),
      ],
    );
  }

  Widget _renderAshaMessages(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    final unread = values.where((value) {
      if (value is! Map) return false;
      return value['recipient_id']?.toString() ==
              widget.user['id']?.toString() &&
          value['read_at'] == null;
    }).length;
    if (values.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('No messages from assigned patients.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (unread > 0)
          ListTile(
            leading: const Icon(Icons.mark_email_unread_outlined),
            title:
                Text('$unread unread patient repl${unread == 1 ? 'y' : 'ies'}'),
          ),
        ...values.map((value) {
          final item = value is Map ? Map<String, dynamic>.from(value) : {};
          final isOutgoing =
              item['sender_id']?.toString() == widget.user['id']?.toString();
          final isUnread = !isOutgoing &&
              item['recipient_id']?.toString() ==
                  widget.user['id']?.toString() &&
              item['read_at'] == null;
          final readStatus = item['read_at'] != null
              ? (isOutgoing ? 'Read by patient' : 'Read')
              : (isOutgoing ? 'Sent · unread' : 'Unread reply');
          return Card(
            child: ListTile(
              title:
                  Text(item['patient_name']?.toString() ?? 'Assigned patient'),
              subtitle: Text([
                item['body']?.toString(),
                item['sent_at'] == null
                    ? null
                    : _formatApiDate(item['sent_at']),
                readStatus,
              ].whereType<String>().join('\n')),
              trailing: isUnread
                  ? IconButton(
                      tooltip: 'Mark reply read',
                      icon: const Icon(Icons.mark_email_read_outlined),
                      onPressed: () =>
                          _markAshaMessageRead(item['id'].toString()),
                    )
                  : null,
            ),
          );
        }),
      ],
    );
  }

  Widget _renderNotifications(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    final unread = values
        .where((value) => value is Map && value['is_read'] != true)
        .length;
    if (values.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(_t('No notifications found.')),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$unread ${_t('unread')} ${_t('Notifications').toLowerCase()}'),
        ...values.map((value) {
          final item = value is Map ? Map<String, dynamic>.from(value) : {};
          final id = item['id']?.toString();
          final isRead = item['is_read'] == true;
          return Card(
            child: ListTile(
              title: Text(item['title']?.toString() ?? _t('Notification')),
              subtitle: Text([
                item['body']?.toString(),
                item['created_at'] == null
                    ? null
                    : _formatApiDate(item['created_at']),
              ].whereType<String>().join('\n')),
              trailing: !isRead && id != null
                  ? TextButton(
                      onPressed: () => _markNotificationRead(id),
                      child: Text(_t('Mark read')),
                    )
                  : const Icon(Icons.done, size: 18),
            ),
          );
        }),
      ],
    );
  }

  Widget _renderPatientMessages(dynamic data) {
    final values = data is List ? data : const <dynamic>[];
    final unread = values.where((value) {
      if (value is! Map) return false;
      return value['recipient_id']?.toString() ==
              widget.user['id']?.toString() &&
          value['read_at'] == null;
    }).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _actionButton(
            _t('Reply to your ASHA worker'), Icons.reply, _replyToAsha),
        if (unread > 0)
          ListTile(
            leading: const Icon(Icons.mark_email_unread_outlined),
            title:
                Text('$unread ${_t('unread')} ${_t('Messages').toLowerCase()}'),
          ),
        if (values.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_t(
                'No messages found. You can send a reply to your ASHA worker.')),
          ),
        ...values.map((value) {
          final map = value is Map ? Map<String, dynamic>.from(value) : {};
          final isIncoming =
              map['sender_id']?.toString() != widget.user['id']?.toString();
          final isOutgoing = !isIncoming;
          final isUnread = isIncoming &&
              map['recipient_id']?.toString() ==
                  widget.user['id']?.toString() &&
              map['read_at'] == null;
          final readStatus = map['read_at'] != null
              ? (isOutgoing ? 'Read by ASHA' : 'Read')
              : (isOutgoing ? 'Sent · unread' : 'Unread');
          return Card(
            child: ListTile(
              title:
                  Text(_t(isIncoming ? 'From your ASHA worker' : 'Your reply')),
              subtitle: Text([
                map['body']?.toString(),
                map['sent_at'] == null ? null : _formatApiDate(map['sent_at']),
                readStatus,
              ].whereType<String>().join('\n')),
              trailing: isUnread
                  ? IconButton(
                      tooltip: _t('Mark message read'),
                      icon: const Icon(Icons.mark_email_read_outlined),
                      onPressed: () =>
                          _markPatientMessageRead(map['id'].toString()),
                    )
                  : null,
            ),
          );
        }),
      ],
    );
  }

  String _formatApiDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    return parsed == null ? value.toString() : parsed.toLocal().toString();
  }

  String _formatApiDateTime(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return value.toString();
    final local = parsed.toLocal();
    return '${formatFollowUpDay(local)} · ${formatTime(local)}';
  }

  String _humanizeAuditAction(dynamic value) {
    final action = value?.toString().trim();
    if (action == null || action.isEmpty) return 'Audit event';
    return action
        .toLowerCase()
        .split('_')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  DateTime? _followUpDateTime(dynamic value) =>
      DateTime.tryParse(value?.toString() ?? '')?.toLocal();

  String _followUpDisplayStatus(Map<String, dynamic> followUp) {
    final supplied = followUp['display_status']?.toString().toUpperCase();
    if (supplied != null && supplied.isNotEmpty) return supplied;
    final status = followUp['status']?.toString().toUpperCase();
    if (status != 'OPEN') return status ?? 'UNKNOWN';
    final dueAt = _followUpDateTime(followUp['due_at']);
    return dueAt != null && dueAt.isBefore(DateTime.now())
        ? 'OVERDUE'
        : 'PENDING';
  }

  String _doctorGrantStatus(Map<String, dynamic> grant) {
    final expiry = DateTime.tryParse(grant['expires_at']?.toString() ?? '');
    if (grant['revoked_at'] != null) return 'Revoked';
    if (expiry != null && expiry.isBefore(DateTime.now())) return 'Expired';
    return 'Active';
  }

  List<dynamic> _followUpsWithStatus(List<dynamic> values, String status) =>
      values.where((value) {
        return value is Map &&
            _followUpDisplayStatus(Map<String, dynamic>.from(value)) == status;
      }).toList();

  Future<void> _retrievePatientReport(
      String patientId, String reportId, String fileName) async {
    try {
      final bytes = await ApiClient.instance
          .getBytes('/patients/$patientId/reports/$reportId');
      if (bytes.isEmpty) {
        _notice('The report is unavailable or contains no data.');
        return;
      }
      final extension = fileName.split('.').last.toLowerCase();
      if (extension == 'jpg' || extension == 'jpeg' || extension == 'png') {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBar(
                  title: Text(fileName,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                Flexible(
                  child: InteractiveViewer(
                    child: Image.memory(Uint8List.fromList(bytes)),
                  ),
                ),
              ],
            ),
          ),
        );
        return;
      }
      if (extension == 'pdf') {
        await Share.shareXFiles(
          [
            XFile.fromData(
              Uint8List.fromList(bytes),
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          subject: fileName,
        );
        return;
      }
      final saved = await FilePicker.platform.saveFile(
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
      );
      if (saved != null) {
        _notice('Report downloaded securely.');
      }
    } catch (e) {
      _notice('Unable to open or download this report: $e');
    }
  }

  Widget _overviewHeading(String title, String subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(title),
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _t(subtitle),
            style: const TextStyle(
                color: AppColors.muted, fontSize: 13, height: 1.4),
          ),
        ],
      );

  Widget _iconTile(IconData icon, Color color) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.mutedSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          color: color == AppColors.danger || color == AppColors.warning
              ? color
              : AppColors.teal,
          size: 20,
        ),
      );

  Widget _statCard(String label, String value, IconData icon,
          {Color color = AppColors.teal, VoidCallback? onTap}) =>
      Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _iconTile(icon, color),
                const SizedBox(height: 11),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 26,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _recordCard(dynamic item) {
    if (item is! Map) {
      return Card(child: ListTile(title: Text(item.toString())));
    }
    final map = Map<String, dynamic>.from(item);
    final doctorProfile = map['doctor_profile'] is Map
        ? Map<String, dynamic>.from(map['doctor_profile'] as Map)
        : null;
    final patientId = map['id']?.toString();
    if ((widget.role == 'DOCTOR' || widget.role == 'ASHA') &&
        widget.tab == 'Patients' &&
        (map['full_name']?.toString().isEmpty ?? true) &&
        map['patient_code'] != null &&
        patientId != null) {
      final profilePath = widget.role == 'DOCTOR'
          ? '/doctors/patients/$patientId'
          : '/asha/patients/$patientId';
      final profileFuture = _patientProfileLookups.putIfAbsent(
        patientId,
        () => ApiClient.instance.get(profilePath),
      );
      return FutureBuilder<Map<String, dynamic>>(
        future: profileFuture,
        builder: (context, snapshot) {
          final patientProfile = snapshot.data ?? const <String, dynamic>{};
          final title = patientProfile['full_name']?.toString() ??
              (snapshot.connectionState == ConnectionState.waiting
                  ? 'Loading patient…'
                  : map['patient_code']?.toString() ?? 'Patient');
          return _recordCard({
            ...map,
            ...patientProfile,
            'full_name': title,
          });
        },
      );
    }
    final identifier = recordIdentifier(map);
    final registeredBy = map['registered_by_name']?.toString();
    final doctorSubtitle = doctorProfile == null
        ? <String>[]
        : [
            doctorProfessionalValue(
              doctorProfile['qualification']?.toString(),
              widget.languageCode,
            ),
            doctorProfessionalValue(
              doctorProfile['specialization']?.toString(),
              widget.languageCode,
            ),
          ].where((value) => value.isNotEmpty).toList();
    String doctorProfileValue(String key) {
      final value = doctorProfile?[key]?.toString();
      return value?.trim().isNotEmpty == true
          ? doctorProfessionalValue(value, widget.languageCode)
          : doctorProfessionalLabel('Not provided', widget.languageCode);
    }

    final title = (map['full_name'] ??
            map['patient_name'] ??
            map['patient_code'] ??
            map['doctor_code'] ??
            map['worker_code'] ??
            map['file_name'] ??
            map['status'] ??
            'Record')
        .toString();
    final accountStatus = widget.role == 'ADMIN' && widget.tab == 'Users'
        ? map['is_active'] != true
            ? 'Inactive'
            : map['activation_complete'] == false
                ? (map['activation_status']?.toString() ?? 'Pending activation')
                : 'Active'
        : null;
    final subtitleParts = <String>[
      if (identifier != null) '${identifier.$1}: ${identifier.$2}',
      if (map['role'] != null) _pretty(map['role'].toString().toLowerCase()),
      if (registeredBy != null && registeredBy.isNotEmpty)
        'Registered by: $registeredBy',
      ...doctorSubtitle,
      ...map.entries
          .where((entry) =>
              entry.value != null &&
              !isInternalIdentifier(entry.key) &&
              !{
                'full_name',
                'patient_name',
                'patient_code',
                'doctor_code',
                'worker_code',
                'registered_by_name',
                'registered_by_worker_code',
                'patient_profile',
                'doctor_profile',
                'asha_profile',
              }.contains(entry.key))
          .take(2)
          .map((entry) =>
              '${_pretty(entry.key)}: ${displayValue(entry.key, entry.value)}'),
    ];
    final subtitle = subtitleParts.join(' · ');
    return Card(
        child: ExpansionTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (accountStatus != null) ...[
                  const SizedBox(width: 8),
                  StatusPill(accountStatus),
                ],
              ],
            ),
            subtitle:
                Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
            children: [
          Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: map.entries
                      .where((entry) =>
                          !isInternalIdentifier(entry.key) &&
                          !(entry.key == 'doctor_profile' &&
                              doctorProfile != null))
                      .map((e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                              '${_pretty(e.key)}: ${displayValue(e.key, e.value)}')))
                      .toList())),
          if (doctorProfile != null) ...[
            const Divider(height: 24),
            Text(
              doctorProfessionalLabel(
                'Professional Information',
                widget.languageCode,
              ),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final (label, key) in const [
              ('Qualification', 'qualification'),
              ('Specialization', 'specialization'),
              ('Medical registration number', 'registration_number'),
            ])
              Text(
                '${doctorProfessionalLabel(label, widget.languageCode)}: '
                '${doctorProfileValue(key)}',
              ),
          ],
          if (widget.role == 'ADMIN' &&
              widget.tab == 'Users' &&
              map['id'] != null)
            _adminUserActions(map),
          if (widget.role == 'ADMIN' &&
              widget.tab == 'Doctor access' &&
              map['id'] != null &&
              map['revoked_at'] == null)
            TextButton(
              onPressed: () => revokeDoctorAccess(map),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              child: const Text('Revoke access'),
            ),
          if (widget.role == 'DOCTOR' &&
              widget.tab == 'Appointments' &&
              map['id'] != null)
            doctorActions(map),
          if (widget.role == 'DOCTOR' &&
              widget.tab == 'Patients' &&
              map['id'] != null)
            doctorPatientActions(map),
          if (widget.role == 'ASHA' &&
              widget.tab == 'Patients' &&
              map['id'] != null)
            patientActions(map)
        ]));
  }

  Widget _adminUserActions(Map<String, dynamic> item) => Wrap(
        spacing: 8,
        children: [
          TextButton(
            onPressed: _busyAdminUserActions.contains(item['id']?.toString())
                ? null
                : () => _editAdminUser(item),
            child: const Text('Edit profile'),
          ),
          TextButton(
            onPressed: _busyAdminUserActions.contains(item['id']?.toString()) ||
                    (item['id']?.toString() ==
                            widget.user['user_id']?.toString() &&
                        item['is_active'] == true)
                ? null
                : () => changeAdminUserStatus(item),
            style: item['is_active'] == true
                ? TextButton.styleFrom(foregroundColor: AppColors.danger)
                : null,
            child: Text(item['is_active'] == true
                ? 'Deactivate account'
                : 'Activate account'),
          ),
          if (item['activation_complete'] == false)
            TextButton(
              onPressed: _busyAdminUserActions.contains(item['id']?.toString())
                  ? null
                  : () => regenerateAdminActivation(item),
              child: const Text('Regenerate activation token'),
            ),
        ],
      );

  Future<void> _showAdminUserDetails(Map<String, dynamic> item) async {
    final doctor = item['doctor_profile'] is Map
        ? Map<String, dynamic>.from(item['doctor_profile'] as Map)
        : <String, dynamic>{};
    final asha = item['asha_profile'] is Map
        ? Map<String, dynamic>.from(item['asha_profile'] as Map)
        : <String, dynamic>{};
    final patient = item['patient_profile'] is Map
        ? Map<String, dynamic>.from(item['patient_profile'] as Map)
        : <String, dynamic>{};
    final status = item['is_active'] != true
        ? 'Inactive'
        : item['activation_complete'] == false
            ? item['activation_status']?.toString() ?? 'Pending activation'
            : 'Active';
    final fields = <MapEntry<String, dynamic>>[
      MapEntry('Role', item['role']),
      MapEntry('Status', status),
      MapEntry('Full name', item['full_name']),
      MapEntry('Phone', item['phone']),
      MapEntry('Email', item['email']),
      MapEntry('Created on', item['created_at']),
      if (doctor['doctor_code'] != null)
        MapEntry('Doctor code', doctor['doctor_code']),
      if (doctor['qualification'] != null)
        MapEntry('Qualification', doctor['qualification']),
      if (doctor['specialization'] != null)
        MapEntry('Specialization', doctor['specialization']),
      if (doctor['registration_number'] != null)
        MapEntry('Registration number', doctor['registration_number']),
      if (doctor['facility_name'] != null)
        MapEntry('Facility', doctor['facility_name']),
      if (asha['worker_code'] != null)
        MapEntry('ASHA code', asha['worker_code']),
      if (asha['village'] != null) MapEntry('Village', asha['village']),
      if (asha['district'] != null) MapEntry('District', asha['district']),
      if (asha['state'] != null) MapEntry('State', asha['state']),
      if (patient['patient_code'] != null)
        MapEntry('Patient code', patient['patient_code']),
    ];
    final editRequested = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item['full_name']?.toString() ?? 'Account details'),
        content: SizedBox(
          width: 440,
          height: 360,
          child: ListView(
            children: [
              for (final entry in fields)
                if (entry.value != null)
                  InfoRow(
                    entry.key,
                    entry.key == 'Created on'
                        ? _formatApiDateTime(entry.value)
                        : displayValue(entry.key, entry.value),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Edit profile'),
          ),
        ],
      ),
    );
    if (editRequested == true && mounted) await _editAdminUser(item);
  }

  Future<void> _editAdminUser(Map<String, dynamic> item) async {
    final userId = item['id']?.toString();
    if (userId == null) {
      notice('The selected account has no user ID.');
      return;
    }
    if (_busyAdminUserActions.contains(userId)) {
      notice('An account action is already in progress.');
      return;
    }
    final isDoctor = item['role'] == 'DOCTOR';
    final doctor = item['doctor_profile'] is Map
        ? Map<String, dynamic>.from(item['doctor_profile'] as Map)
        : <String, dynamic>{};
    final asha = item['asha_profile'] is Map
        ? Map<String, dynamic>.from(item['asha_profile'] as Map)
        : <String, dynamic>{};
    LocationSelection? initialLocation;
    if (item['role'] == 'ASHA' && asha['state_lgd_code'] != null) {
      initialLocation = LocationSelection(
        stateCode: asha['state_lgd_code']?.toString(),
        stateName: asha['state']?.toString(),
        districtCode: asha['district_lgd_code']?.toString(),
        districtName: asha['district']?.toString(),
        subdistrictCode: asha['subdistrict_lgd_code']?.toString(),
        villageCode: asha['village_lgd_code']?.toString(),
        villageName: asha['village']?.toString(),
      );
    }
    final values = <String, String>{
      'full_name': item['full_name']?.toString() ?? '',
      'phone': item['phone']?.toString() ?? '',
      'email': item['email']?.toString() ?? '',
      if (isDoctor) ...{
        'registration_number': doctor['registration_number']?.toString() ?? '',
        'facility_name': doctor['facility_name']?.toString() ?? '',
        'facility_address': doctor['facility_address']?.toString() ?? '',
      },
    };
    final fields = values.map(
      (key, value) => MapEntry(key, TextEditingController(text: value)),
    );
    final qualificationOtherController = TextEditingController(
      text: doctorInitialCustomValue(
        doctor['qualification']?.toString(),
        doctorQualifications,
      ),
    );
    final specializationOtherController = TextEditingController(
      text: doctorInitialCustomValue(
        doctor['specialization']?.toString(),
        doctorSpecializations,
      ),
    );
    String? qualificationSelection = doctorInitialSelection(
      doctor['qualification']?.toString(),
      doctorQualifications,
    );
    String? specializationSelection = doctorInitialSelection(
      doctor['specialization']?.toString(),
      doctorSpecializations,
    );
    LocationSelection? selectedLocation = initialLocation;
    var locationChanged = false;
    final formKey = GlobalKey<FormState>();
    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text('Edit ${item['role'] ?? 'user'} account'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final entry in fields.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TextFormField(
                            controller: entry.value,
                            keyboardType: entry.key == 'phone'
                                ? TextInputType.phone
                                : entry.key == 'email'
                                    ? TextInputType.emailAddress
                                    : TextInputType.text,
                            validator: (value) {
                              final input = value?.trim() ?? '';
                              if (entry.key == 'full_name' &&
                                  input.length < 2) {
                                return 'Enter a valid full name.';
                              }
                              if (entry.key == 'phone' &&
                                  !RegExp(r'^\d{10,15}$').hasMatch(input)) {
                                return 'Enter a valid 10–15 digit phone number.';
                              }
                              if (entry.key == 'email' &&
                                  input.isNotEmpty &&
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(input)) {
                                return 'Enter a valid email address.';
                              }
                              return null;
                            },
                            decoration:
                                InputDecoration(labelText: _pretty(entry.key)),
                          ),
                        ),
                      if (isDoctor) ...[
                        const SizedBox(height: 8),
                        DoctorProfessionalFields(
                          qualification: qualificationSelection,
                          specialization: specializationSelection,
                          qualificationOtherController:
                              qualificationOtherController,
                          specializationOtherController:
                              specializationOtherController,
                          languageCode: widget.languageCode,
                          onQualificationChanged: (value) => setDialogState(
                            () => qualificationSelection = value,
                          ),
                          onSpecializationChanged: (value) => setDialogState(
                            () => specializationSelection = value,
                          ),
                        ),
                      ],
                      if (item['role'] == 'ASHA') ...[
                        const SizedBox(height: 12),
                        LocationSelector(
                          initialValue: initialLocation,
                          languageCode: widget.languageCode,
                          onChanged: (value) => setDialogState(() {
                            selectedLocation = value;
                            locationChanged = true;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(
                  isDoctor
                      ? doctorProfessionalLabel('Cancel', widget.languageCode)
                      : 'Cancel',
                ),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState?.validate() != true) return;
                  if (item['role'] == 'ASHA' &&
                      locationChanged &&
                      selectedLocation?.isComplete != true) {
                    notice('Select the complete ASHA service-area location.');
                    return;
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: Text(
                  isDoctor
                      ? doctorProfessionalLabel('Save', widget.languageCode)
                      : 'Save',
                ),
              ),
            ],
          ),
        ),
      );
      if (result != true) return;

      final name = fields['full_name']!.text.trim();
      final phone = fields['phone']!.text.trim();
      final email = fields['email']!.text.trim();
      final body = <String, dynamic>{
        'full_name': name,
        'phone': phone,
        'email': email.isEmpty ? null : email,
        for (final entry in fields.entries)
          if (!{'full_name', 'phone', 'email'}.contains(entry.key))
            entry.key: entry.value.text.trim(),
        if (isDoctor) ...{
          'qualification': qualificationSelection == 'Other'
              ? qualificationOtherController.text.trim()
              : qualificationSelection ?? '',
          'specialization': specializationSelection == 'Other'
              ? specializationOtherController.text.trim()
              : specializationSelection ?? '',
        },
        if (item['role'] == 'ASHA' &&
            locationChanged &&
            selectedLocation?.isComplete == true)
          ...selectedLocation!.toApiFields(),
      };
      setState(() => _busyAdminUserActions.add(userId));
      try {
        await ApiClient.instance.patch('/admin/users/$userId', body: body);
        notice('Account profile updated.');
        await _refresh();
      } catch (e) {
        notice(e.toString());
      } finally {
        if (mounted) {
          setState(() => _busyAdminUserActions.remove(userId));
        }
      }
    } finally {
      for (final controller in fields.values) {
        controller.dispose();
      }
      qualificationOtherController.dispose();
      specializationOtherController.dispose();
    }
  }

  Future<void> changeAdminUserStatus(Map<String, dynamic> item) async {
    final active = item['is_active'] == true;
    if (active) {
      final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Deactivate account?'),
              content: Text(
                  'Deactivate ${item['full_name'] ?? 'this account'}? Existing assignments and records will be preserved.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel')),
                FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                    ),
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Deactivate')),
              ],
            ),
          ) ??
          false;
      if (!confirmed || !mounted) return;
    }

    await setUserStatus(item['id'].toString(), !active);
  }

  Future<void> setUserStatus(String id, bool active) async {
    if (_busyAdminUserActions.contains(id)) return;
    setState(() => _busyAdminUserActions.add(id));
    try {
      await ApiClient.instance.patch('/admin/users/$id/status',
          query: {'is_active': active.toString()});
      notice('Account status updated.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    } finally {
      if (mounted) {
        setState(() => _busyAdminUserActions.remove(id));
      }
    }
  }

  Future<void> revokeDoctorAccess(Map<String, dynamic> grant) async {
    final grantId = grant['id']?.toString();
    if (grantId == null || _busyGrantActions.contains(grantId)) return;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Revoke doctor access?'),
            content: Text(
              'Revoke Dr. ${grant['doctor_name'] ?? 'this doctor'} access to ${grant['patient_code'] ?? 'this patient'}?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Revoke access'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _busyGrantActions.add(grantId));
    try {
      await ApiClient.instance.delete(
        '/admin/patients/${grant['patient_id']}/doctor-access/${grant['id']}',
      );
      notice('Doctor access revoked.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    } finally {
      if (mounted) {
        setState(() => _busyGrantActions.remove(grantId));
      }
    }
  }

  Widget doctorActions(Map<String, dynamic> item) =>
      Wrap(spacing: 8, children: [
        if (item['patient_id'] != null && item['status'] != 'CANCELLED')
          TextButton(
              onPressed: () => viewPatientRecord(
                    item['patient_id'].toString(),
                    appointmentId: item['id']?.toString(),
                  ),
              child: const Text(
                  'View appointment, health record & described condition')),
        if (item['status'] == 'SCHEDULED' || item['status'] == 'RESCHEDULED')
          TextButton(
              onPressed: () =>
                  updateAppointment(item['id'].toString(), 'CONFIRMED'),
              child: const Text('Confirm appointment')),
        if (item['status'] == 'SCHEDULED' ||
            item['status'] == 'CONFIRMED' ||
            item['status'] == 'RESCHEDULED') ...[
          TextButton(
              onPressed: item['patient_id'] == null
                  ? null
                  : () => createFollowUp(
                        item['patient_id'].toString(),
                        appointmentId: item['id'].toString(),
                      ),
              child: const Text('Schedule follow-up')),
          TextButton(
              onPressed: () => rescheduleAppointment(item),
              child: const Text('Reschedule')),
          TextButton(
              onPressed: () =>
                  confirmAttendance(item['id'].toString(), 'ATTENDED'),
              child: const Text('Confirm attended')),
          TextButton(
              onPressed: () =>
                  confirmAttendance(item['id'].toString(), 'MISSED'),
              child: const Text('Confirm missed')),
          TextButton(
              onPressed: () =>
                  updateAppointment(item['id'].toString(), 'CANCELLED'),
              child: const Text('Cancel')),
        ],
        if (item['status'] != 'CANCELLED')
          TextButton(
              onPressed: () => consult(item['id'].toString()),
              child: const Text('Add consultation')),
      ]);
  Widget patientActions(Map<String, dynamic> item) =>
      Wrap(spacing: 8, children: [
        if (item['activation_complete'] == false)
          TextButton(
            onPressed: () => regeneratePatientActivation(item),
            child: const Text('Regenerate activation token'),
          ),
        TextButton(
            onPressed: () => viewPatientRecord(item['id'].toString()),
            child: const Text('Health record & condition')),
        TextButton(
          onPressed: () => viewPatientTimeline(
            item['id'].toString(),
            patientName: item['full_name']?.toString(),
          ),
          child: const Text('Patient timeline'),
        ),
        TextButton(
            onPressed: () => editPatient(item),
            child: const Text('Edit demographics')),
        TextButton(
            onPressed: () => recordVitals(item['id'].toString()),
            child: const Text('Record vitals')),
        TextButton(
            onPressed: () => sendMessage(item['id'].toString()),
            child: const Text('Send message')),
        TextButton(
            onPressed: () => uploadReport(item['id'].toString()),
            child: const Text('Upload report')),
        TextButton(
            onPressed: () => scheduleAppointment(item['id'].toString()),
            child: const Text('Schedule appointment')),
      ]);

  Widget doctorPatientActions(Map<String, dynamic> item) =>
      Wrap(spacing: 8, children: [
        TextButton(
            onPressed: () => viewPatientRecord(item['id'].toString()),
            child: const Text('Health record & condition')),
        TextButton(
          onPressed: () => viewPatientTimeline(
            item['id'].toString(),
            patientName: item['full_name']?.toString(),
          ),
          child: const Text('Patient timeline'),
        ),
        TextButton(
            onPressed: () => createFollowUp(item['id'].toString()),
            child: const Text('Schedule follow-up')),
      ]);

  Future<void> registerPatient() async {
    final c = List.generate(6, (_) => TextEditingController());
    final consent = ValueNotifier<bool>(false);
    LocationSelection? initialLocation;
    try {
      final ashaProfile = await ApiClient.instance.get('/asha/profile');
      if (ashaProfile['state_lgd_code'] != null) {
        initialLocation = LocationSelection(
          stateCode: ashaProfile['state_lgd_code']?.toString(),
          stateName: ashaProfile['state']?.toString(),
          districtCode: ashaProfile['district_lgd_code']?.toString(),
          districtName: ashaProfile['district']?.toString(),
          subdistrictCode: ashaProfile['subdistrict_lgd_code']?.toString(),
          villageCode: ashaProfile['village_lgd_code']?.toString(),
          villageName: ashaProfile['village']?.toString(),
        );
      }
    } catch (error) {
      notice(
        'Unable to load your assigned service-area default. Select the patient location manually. $error',
      );
    }
    if (!mounted) return;
    LocationSelection? selectedLocation = initialLocation;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Register patient'),
            content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                    child: Column(children: [
                  for (var i = 0; i < 6; i++)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: TextField(
                            controller: c[i],
                            decoration: InputDecoration(
                                labelText: [
                              'Full name',
                              'Mobile number',
                              'Date of birth (DD/MM/YYYY, optional)',
                              'Gender',
                              'Blood group',
                              'Address',
                            ][i]))),
                  LocationSelector(
                    initialValue: initialLocation,
                    languageCode: widget.languageCode,
                    onChanged: (value) => setDialogState(
                      () => selectedLocation = value,
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                      valueListenable: consent,
                      builder: (_, v, __) => CheckboxListTile(
                          value: v,
                          onChanged: (x) => consent.value = x ?? false,
                          title: const Text(
                              'Patient registration consent recorded'))),
                ]))),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Register'))
            ]),
      ),
    );
    if (result == true) {
      final validationError =
          validateRegistration(c, consent.value, selectedLocation);
      if (validationError != null) {
        notice(validationError);
        for (final x in c) {
          x.dispose();
        }
        consent.dispose();
        return;
      }
      try {
        final created = await ApiClient.instance.post('/asha/patients', body: {
          'full_name': c[0].text.trim(),
          'phone': c[1].text.trim(),
          'date_of_birth': _parseDobToIso(c[2].text),
          'gender': c[3].text.trim().isEmpty ? null : c[3].text.trim(),
          'blood_group': c[4].text.trim().isEmpty ? null : c[4].text.trim(),
          'address': c[5].text.trim(),
          ...selectedLocation!.toApiFields(),
          'consent_granted': consent.value
        });
        final activation = created['activation'] is Map
            ? Map<String, dynamic>.from(created['activation'] as Map)
            : <String, dynamic>{
                'token': created['activation_token'],
                'expires_at': null,
              };
        final account = created['account'] is Map
            ? Map<String, dynamic>.from(created['account'] as Map)
            : created;
        if (activation['token'] is String) {
          await showActivationTokenDialog(
            fullName: account['name']?.toString() ??
                created['full_name']?.toString() ??
                'Patient',
            role: 'Patient',
            phone: account['phone']?.toString() ??
                created['phone']?.toString() ??
                '',
            patientId:
                account['patient_id']?.toString() ?? created['id']?.toString(),
            token: activation['token'].toString(),
            expiresAt: activation['expires_at'],
          );
        } else {
          notice(
              'Patient was registered, but activation details were not returned. Contact an administrator before sharing account instructions.');
        }
        await _refresh();
      } catch (e) {
        notice(e.toString());
      }
    }
    for (final x in c) {
      x.dispose();
    }
    consent.dispose();
  }

  String? _parseDobToIso(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(trimmed);
    if (match == null) return null;
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    final parsed = DateTime(year, month, day);
    if (parsed.year != year ||
        parsed.month != month ||
        parsed.day != day ||
        parsed.isAfter(DateTime.now())) {
      return null;
    }
    return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  String? validateRegistration(
    List<TextEditingController> fields,
    bool consentGranted,
    LocationSelection? location,
  ) {
    final requiredLabels = <int, String>{
      0: 'full name',
      1: 'mobile number',
      5: 'address',
    };
    for (final entry in requiredLabels.entries) {
      if (fields[entry.key].text.trim().isEmpty) {
        return 'Enter the patient ${entry.value}.';
      }
    }
    if (fields[0].text.trim().length < 2) {
      return 'Patient name must contain at least 2 characters.';
    }
    if (!RegExp(r'^\d{10,15}$').hasMatch(fields[1].text.trim())) {
      return 'Enter a valid 10–15 digit mobile number.';
    }
    final date = fields[2].text.trim();
    if (date.isNotEmpty && _parseDobToIso(date) == null) {
      return 'Enter date of birth as DD/MM/YYYY.';
    }
    if (location?.isUsable != true) {
      return 'Select or enter the patient state, district and village.';
    }
    if (!consentGranted) return 'Patient registration consent is required.';
    return null;
  }

  Future<void> editPatient(Map<String, dynamic> patient) async {
    final fields = <String, TextEditingController>{
      'full_name':
          TextEditingController(text: patient['full_name']?.toString()),
      'address': TextEditingController(text: patient['address']?.toString()),
      'emergency_contact':
          TextEditingController(text: patient['emergency_contact']?.toString()),
    };
    final initialLocation = LocationSelection(
      stateCode: patient['state_lgd_code']?.toString(),
      stateName: patient['state']?.toString(),
      districtCode: patient['district_lgd_code']?.toString(),
      districtName: patient['district']?.toString(),
      subdistrictCode: patient['subdistrict_lgd_code']?.toString(),
      villageCode: patient['village_lgd_code']?.toString(),
      villageName: patient['village']?.toString(),
    );
    LocationSelection? selectedLocation =
        initialLocation.isComplete ? initialLocation : null;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Edit patient demographics'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  ...fields.entries.map((entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TextField(
                          controller: entry.value,
                          decoration:
                              InputDecoration(labelText: _pretty(entry.key)),
                          keyboardType: entry.key == 'emergency_contact'
                              ? TextInputType.phone
                              : TextInputType.text,
                        ),
                      )),
                  LocationSelector(
                    initialValue: initialLocation,
                    languageCode: widget.languageCode,
                    onChanged: (value) => setDialogState(
                      () => selectedLocation = value,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == true) {
      final fullName = fields['full_name']!.text.trim();
      final address = fields['address']!.text.trim();
      if (fullName.length < 2 ||
          address.length < 3 ||
          (selectedLocation != null && !selectedLocation!.isComplete)) {
        notice('Complete the required demographic fields before saving.');
      } else {
        try {
          await ApiClient.instance
              .patch('/asha/patients/${patient['id']}', body: {
            'full_name': fullName,
            'address': address,
            if (selectedLocation?.isComplete == true)
              ...selectedLocation!.toApiFields(),
            'emergency_contact':
                fields['emergency_contact']!.text.trim().isEmpty
                    ? null
                    : fields['emergency_contact']!.text.trim(),
          });
          notice('Patient demographics updated.');
          await _refresh();
        } catch (e) {
          notice(e.toString());
        }
      }
    }
    for (final controller in fields.values) {
      controller.dispose();
    }
  }

  Future<void> viewPatientRecord(
    String patientId, {
    String? appointmentId,
  }) async {
    final profilePath = widget.role == 'DOCTOR'
        ? '/doctors/patients/$patientId'
        : '/asha/patients/$patientId';
    final requests = <Future<dynamic>>[
      ApiClient.instance.get(profilePath),
      ApiClient.instance.getList('/patients/$patientId/vitals'),
      ApiClient.instance.getList('/patients/$patientId/medical-history'),
      ApiClient.instance.getList('/patients/$patientId/allergies'),
      ApiClient.instance.getList('/patients/$patientId/medications'),
      ApiClient.instance.getList('/patients/$patientId/reports'),
      ApiClient.instance.getList('/patients/$patientId/condition-statements'),
    ];
    final conditionStatementsIndex = requests.length - 1;
    final treatmentHistoryIndex =
        widget.role == 'DOCTOR' ? requests.length : null;
    if (treatmentHistoryIndex != null) {
      requests.add(ApiClient.instance
          .get('/doctors/patients/$patientId/treatment-history'));
    }
    final appointmentDetailsIndex =
        widget.role == 'DOCTOR' && appointmentId != null
            ? requests.length
            : null;
    if (appointmentDetailsIndex != null) {
      requests
          .add(ApiClient.instance.get('/doctors/appointments/$appointmentId'));
    }
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(
          width: 560,
          height: 640,
          child: FutureBuilder<List<dynamic>>(
            future: Future.wait<dynamic>(requests),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Unable to load the patient health record.'),
                      const SizedBox(height: 8),
                      Text(snapshot.error.toString()),
                    ],
                  ),
                );
              }
              final values = snapshot.data!;
              final profile = values[0] as Map;
              final treatment = treatmentHistoryIndex == null
                  ? <String, dynamic>{}
                  : Map<String, dynamic>.from(
                      values[treatmentHistoryIndex] as Map);
              final appointment = appointmentDetailsIndex == null
                  ? null
                  : values[appointmentDetailsIndex] as Map;
              return Column(
                children: [
                  AppBar(
                    automaticallyImplyLeading: false,
                    title: Text(
                        profile['full_name']?.toString() ?? 'Patient record'),
                    actions: [
                      IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close)),
                    ],
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (appointment != null)
                          recordMapCard('Appointment', appointment),
                        if (profile['registered_by_name'] != null &&
                            profile['registered_by_name']
                                .toString()
                                .trim()
                                .isNotEmpty)
                          Card(
                            child: ListTile(
                              title: Text(
                                profile['registered_by_name'].toString(),
                              ),
                              subtitle: const Text('ASHA worker'),
                              trailing:
                                  profile['registered_by_worker_code'] == null
                                      ? null
                                      : Text(
                                          'ID: ${profile['registered_by_worker_code']}',
                                        ),
                            ),
                          ),
                        recordMapCard(
                          'Profile',
                          Map<String, dynamic>.from(profile)
                            ..remove('registered_by_name')
                            ..remove('registered_by_worker_code'),
                        ),
                        recordListCard('Vitals', values[1] as List),
                        recordListCard('Medical history', values[2] as List),
                        recordListCard('Allergies', values[3] as List),
                        recordListCard('Medications', values[4] as List),
                        recordListCard(
                          'Medical reports',
                          values[5] as List,
                          patientId: patientId,
                        ),
                        PatientConditionStatementsSection(
                          patientId: patientId,
                          statements: values[conditionStatementsIndex] as List,
                          isPatient: false,
                        ),
                        if (treatmentHistoryIndex != null) ...[
                          recordListCard(
                            'Previous consultations',
                            treatment['consultations'] as List? ?? const [],
                          ),
                          recordListCard(
                            'Previous prescriptions',
                            treatment['prescriptions'] as List? ?? const [],
                          ),
                          recordListCard(
                            'Follow-ups and treatments',
                            treatment['follow_ups'] as List? ?? const [],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> viewPatientTimeline(
    String patientId, {
    String? patientName,
  }) async {
    final isDoctor = widget.role == 'DOCTOR';
    final requests = <Future<dynamic>>[
      ApiClient.instance.getList(
        isDoctor ? '/doctors/appointments' : '/asha/appointments',
      ),
      ApiClient.instance.getList(
        isDoctor ? '/doctors/follow-ups' : '/asha/follow-ups',
      ),
      ApiClient.instance.getList('/patients/$patientId/reports'),
      ApiClient.instance.getList('/patients/$patientId/vitals'),
      ApiClient.instance.getList('/patients/$patientId/condition-statements'),
    ];
    final historyIndex = isDoctor ? requests.length : null;
    if (historyIndex != null) {
      requests.add(ApiClient.instance
          .get('/doctors/patients/$patientId/treatment-history'));
    }
    final future = Future.wait<dynamic>(requests).then((values) {
      final appointments = (values[0] as List)
          .where((value) =>
              value is Map && value['patient_id']?.toString() == patientId)
          .toList();
      final followUps = isDoctor
          ? ((values[historyIndex!] as Map)['follow_ups'] as List? ??
                  const <dynamic>[])
              .toList()
          : (values[1] as List)
              .where((value) =>
                  value is Map && value['patient_id']?.toString() == patientId)
              .toList();
      final history = historyIndex == null
          ? const <String, dynamic>{}
          : Map<String, dynamic>.from(values[historyIndex] as Map);
      return <String, dynamic>{
        'appointments': appointments,
        'follow_ups': followUps,
        'reports': values[2],
        'vitals': values[3],
        'condition_statements': values[4],
        'consultations': history['consultations'] ?? const <dynamic>[],
        'prescriptions': history['prescriptions'] ?? const <dynamic>[],
      };
    });

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: SizedBox(
          width: MediaQuery.sizeOf(dialogContext).width * 0.9,
          height: MediaQuery.sizeOf(dialogContext).height * 0.82,
          child: FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined,
                          color: AppColors.danger),
                      const SizedBox(height: 8),
                      const Text('Unable to load the patient timeline.'),
                      const SizedBox(height: 8),
                      Text(snapshot.error.toString()),
                    ],
                  ),
                );
              }
              final data = snapshot.data!;
              final entries = buildPatientTimeline(
                appointments: data['appointments'],
                followUps: data['follow_ups'],
                consultations: data['consultations'],
                prescriptions: data['prescriptions'],
                reports: data['reports'],
                vitals: data['vitals'],
                conditionStatements: data['condition_statements'],
              );
              return Column(
                children: [
                  AppBar(
                    automaticallyImplyLeading: false,
                    title: Text(
                      patientName == null || patientName.trim().isEmpty
                          ? 'Patient timeline'
                          : '${patientName.trim()} · Timeline',
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Close timeline',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: PatientTimeline(entries: entries),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget recordMapCard(String title, Map<dynamic, dynamic> values) => Card(
        child: ExpansionTile(
          initiallyExpanded: true,
          title: Text(title),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(values.entries
                  .where((entry) =>
                      entry.value != null && !isInternalIdentifier(entry.key))
                  .map((entry) =>
                      '${_pretty(entry.key.toString())}: ${displayValue(entry.key.toString(), entry.value)}')
                  .join('\n')),
            ),
          ],
        ),
      );

  Widget statPair(Widget first, Widget second) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                first,
                const SizedBox(height: 14),
                second,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: 14),
              Expanded(child: second),
            ],
          );
        },
      );

  Widget recordListCard(
    String title,
    List values, {
    String? patientId,
  }) =>
      Card(
        child: ExpansionTile(
          title: Text('$title (${values.length})'),
          children: values.isEmpty
              ? [const ListTile(title: Text('No records found.'))]
              : values
                  .map((value) => ListTile(
                        title: Text(value is Map && value['title'] != null
                            ? value['title'].toString()
                            : value is Map && value['diagnosis'] != null
                                ? value['diagnosis'].toString()
                                : value is Map && value['file_name'] != null
                                    ? value['file_name'].toString()
                                    : _pretty(title)),
                        subtitle: Text(value is Map
                            ? value.entries
                                .where((entry) => entry.value != null)
                                .map((entry) =>
                                    '${_pretty(entry.key.toString())}: ${entry.value}')
                                .join(' · ')
                            : value.toString()),
                        trailing: patientId != null &&
                                value is Map &&
                                value['id'] != null &&
                                value['file_name'] != null
                            ? IconButton(
                                tooltip: 'Open report securely',
                                onPressed: () => _retrievePatientReport(
                                  patientId,
                                  value['id'].toString(),
                                  value['file_name'].toString(),
                                ),
                                icon: const Icon(Icons.open_in_new),
                              )
                            : null,
                      ))
                  .toList(),
        ),
      );

  Future<void> scheduleAppointment(String patientId) async {
    List<dynamic> doctors;
    try {
      doctors = await ApiClient.instance.getList('/asha/doctors', query: {
        'patient_id': patientId,
      });
    } catch (e) {
      notice(e.toString());
      return;
    }
    if (!mounted) return;
    if (doctors.isEmpty) {
      notice('No active, activated doctors are available.');
      return;
    }

    final reason = TextEditingController();
    final doctorSearch = TextEditingController();
    var selectedDoctorId = (doctors.first as Map)['id'].toString();
    var selectedDay = DateTime.now().add(const Duration(days: 1));
    DateTime? selectedSlot;
    Future<_AppointmentAvailability> slotsFuture =
        availability0(selectedDoctorId, selectedDay);

    final selection = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final search = doctorSearch.text.trim().toLowerCase();
          final visibleDoctors = doctors.whereType<Map>().where((doctor) {
            final haystack = [
              doctor['full_name'],
              doctor['specialization'],
              doctor['qualification'],
              doctor['facility_name'],
              doctor['facility_address'],
            ].whereType<Object>().join(' ').toLowerCase();
            return search.isEmpty || haystack.contains(search);
          }).toList();
          return AlertDialog(
            title: const Text('Schedule appointment'),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: doctorSearch,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Search doctors',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 220,
                      child: visibleDoctors.isEmpty
                          ? const Center(child: Text('No matching doctors.'))
                          : ListView(
                              children: visibleDoctors.map((doctor) {
                                final id = doctor['id'].toString();
                                return RadioListTile<String>(
                                  value: id,
                                  groupValue: selectedDoctorId,
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setDialogState(() {
                                      selectedDoctorId = value;
                                      selectedSlot = null;
                                      slotsFuture =
                                          availability0(value, selectedDay);
                                    });
                                  },
                                  isThreeLine: true,
                                  title: Text(
                                    doctor['full_name']?.toString() ??
                                        'Doctor',
                                  ),
                                  subtitle: Text([
                                    'Specialization: ${doctor['specialization'] ?? 'Not provided'}',
                                    if (doctor['qualification'] != null)
                                      'Qualification: ${doctor['qualification']}',
                                    if (doctor['facility_name'] != null)
                                      'Facility: ${doctor['facility_name']}',
                                    'Address: ${doctor['facility_address']?.toString().trim().isNotEmpty == true ? doctor['facility_address'] : 'Not provided'}',
                                  ].join('\n')),
                                );
                              }).toList(),
                            ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final day = await showDatePicker(
                          context: context,
                          firstDate: DateTime.now(),
                          lastDate:
                              DateTime.now().add(const Duration(days: 90)),
                          initialDate: selectedDay,
                        );
                        if (!context.mounted) return;
                        if (day == null) return;
                        setDialogState(() {
                          selectedDay = day;
                          selectedSlot = null;
                          slotsFuture =
                              availability0(selectedDoctorId, selectedDay);
                        });
                      },
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text('Date · ${formatDay(selectedDay)}'),
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<_AppointmentAvailability>(
                      future: slotsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return Text(snapshot.error.toString());
                        }
                        final slots =
                            snapshot.data?.availableSlots ?? const <DateTime>[];
                        final busySlots = snapshot.data?.bookedSlots ??
                            const <DateTimeRange>[];
                        final bookedText = busySlots.isEmpty
                            ? 'No booked slots.'
                            : 'Booked: ${busySlots.map((slot) => '${formatTime(slot.start)}-${formatTime(slot.end)}').join(', ')}';
                        if (slots.isEmpty) {
                          return Text(
                              'No available slots for this day. $bookedText');
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(bookedText,
                                style: const TextStyle(color: AppColors.muted)),
                            DropdownButtonFormField<DateTime>(
                              value: selectedSlot,
                              decoration: const InputDecoration(
                                  labelText: 'Available slot'),
                              items: slots
                                  .map((slot) => DropdownMenuItem<DateTime>(
                                        value: slot,
                                        child: Text(formatTime(slot)),
                                      ))
                                  .toList(),
                              onChanged: (value) =>
                                  setDialogState(() => selectedSlot = value),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reason,
                      maxLines: 2,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Appointment purpose',
                        hintText: 'Reason for this appointment',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: selectedSlot == null || reason.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, {
                          'doctor_id': selectedDoctorId,
                          'scheduled_at': formatWithTimezone(selectedSlot!),
                          'reason': reason.text.trim(),
                        }),
                child: const Text('Schedule'),
              ),
            ],
          );
        },
      ),
    );
    reason.dispose();
    doctorSearch.dispose();
    if (selection == null) return;
    try {
      await ApiClient.instance
          .post('/asha/patients/$patientId/appointments', body: selection);
      notice('Appointment created.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<_AppointmentAvailability> availability0(
      String doctorId, DateTime day) async {
    final dayText =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final response =
        await ApiClient.instance.get('/doctors/$doctorId/availability', query: {
      'day': dayText,
      'timezone_offset_minutes': day.timeZoneOffset.inMinutes.toString(),
    });
    final available = (response['available_slots'] as List? ??
            const <dynamic>[])
        .whereType<Map>()
        .map(
            (slot) => DateTime.tryParse(slot['start_at'].toString())?.toLocal())
        .whereType<DateTime>()
        .toList();
    final booked = (response['busy_slots'] as List? ?? const <dynamic>[])
        .whereType<Map>()
        .map((slot) {
          final start =
              DateTime.tryParse(slot['scheduled_at'].toString())?.toLocal();
          final end =
              DateTime.tryParse(slot['scheduled_end_at'].toString())?.toLocal();
          return start == null || end == null
              ? null
              : DateTimeRange(start: start, end: end);
        })
        .whereType<DateTimeRange>()
        .toList();
    return _AppointmentAvailability(
      availableSlots: available,
      bookedSlots: booked,
    );
  }

  String formatWithTimezone(DateTime value) {
    final offset = value.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final minutes = offset.inMinutes.abs();
    final hours = (minutes ~/ 60).toString().padLeft(2, '0');
    final remainder = (minutes % 60).toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}T'
        '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}:00'
        '$sign$hours:$remainder';
  }

  String formatTime(DateTime value) {
    final hour =
        value.hour == 0 ? 12 : (value.hour > 12 ? value.hour - 12 : value.hour);
    final minute = value.minute.toString().padLeft(2, '0');
    final suffix = value.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  String formatFollowUpDay(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${(value.year % 100).toString().padLeft(2, '0')}';

  String formatDay(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  Future<bool> formDialog(
    String title,
    List<TextEditingController> controllers,
    List<String> labels,
    String submit, {
    String? description,
    List<FormFieldValidator<String>?>? validators,
    Set<int> digitsOnlyFields = const {},
  }) async {
    final formKey = GlobalKey<FormState>();
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (description != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(description),
                        ),
                      for (var i = 0; i < controllers.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TextFormField(
                            controller: controllers[i],
                            keyboardType: digitsOnlyFields.contains(i)
                                ? TextInputType.number
                                : TextInputType.text,
                            inputFormatters: digitsOnlyFields.contains(i)
                                ? tenDigitMobileInputFormatters()
                                : null,
                            validator:
                                validators != null && i < validators.length
                                    ? validators[i]
                                    : null,
                            decoration: InputDecoration(labelText: labels[i]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() != true) return;
                  Navigator.pop(ctx, true);
                },
                child: Text(submit),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> recordVitals(String patientId) async {
    final c = List.generate(9, (_) => TextEditingController());
    final ok = await formDialog(
        'Record patient vitals',
        c,
        [
          'Temperature °C',
          'Pulse rate',
          'Systolic BP',
          'Diastolic BP',
          'Respiratory rate',
          'Oxygen saturation %',
          'Blood sugar mg/dL',
          'Weight kg',
          'Notes'
        ],
        'Save vitals');
    if (ok) {
      int? n(int i) =>
          c[i].text.trim().isEmpty ? null : int.tryParse(c[i].text.trim());
      double? d(int i) =>
          c[i].text.trim().isEmpty ? null : double.tryParse(c[i].text.trim());
      try {
        await ApiClient.instance
            .post('/asha/patients/$patientId/vitals', body: {
          'temperature_c': d(0),
          'pulse_rate': n(1),
          'systolic_bp': n(2),
          'diastolic_bp': n(3),
          'respiratory_rate': n(4),
          'oxygen_saturation': d(5),
          'blood_sugar_mg_dl': d(6),
          'weight_kg': d(7),
          'notes': c[8].text.trim().isEmpty ? null : c[8].text.trim()
        });
        notice('Vitals saved.');
      } catch (e) {
        notice(e.toString());
      }
    }
    for (final x in c) {
      x.dispose();
    }
  }

  Future<void> sendMessage(String patientId) async {
    final c = TextEditingController();
    final ok =
        await formDialog('Send patient message', [c], ['Message'], 'Send');
    if (ok) {
      try {
        await ApiClient.instance.post('/asha/patients/$patientId/messages',
            body: {'body': c.text.trim()});
        notice('Message sent.');
      } catch (e) {
        notice(e.toString());
      }
    }
    c.dispose();
  }

  Future<void> uploadReport(String patientId) async {
    try {
      final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
          withData: true);
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.single;
      final bytes = file.bytes;
      if (bytes == null) {
        notice('Unable to read the selected file.');
        return;
      }
      final extension = (file.extension ?? '').toLowerCase();
      final mime = extension == 'pdf'
          ? 'application/pdf'
          : extension == 'png'
              ? 'image/png'
              : 'image/jpeg';
      await ApiClient.instance.uploadBytes('/asha/patients/$patientId/reports',
          fileName: file.name, bytes: bytes, mimeType: mime);
      notice('Medical report uploaded.');
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<void> createFollowUp(
    String patientId, {
    String? appointmentId,
    String? consultationId,
    String? prescriptionId,
  }) async {
    final reason = TextEditingController();
    final instructions = TextEditingController();
    final initialDue = DateTime.now().add(const Duration(days: 7));
    var dueDate = DateUtils.dateOnly(initialDue);
    var dueTime = TimeOfDay.fromDateTime(initialDue);
    final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) {
              final dueAt = DateTime(
                dueDate.year,
                dueDate.month,
                dueDate.day,
                dueTime.hour,
                dueTime.minute,
              );
              final dueIsInFuture = dueAt.isAfter(DateTime.now());
              return AlertDialog(
                title: const Text('Schedule follow-up'),
                content: SizedBox(
                  width: 440,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showDatePicker(
                              context: context,
                              firstDate: DateUtils.dateOnly(DateTime.now()),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 365 * 5)),
                              initialDate: dueDate,
                            );
                            if (selected != null) {
                              setDialogState(() => dueDate = selected);
                            }
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text('Date · ${formatFollowUpDay(dueDate)}'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showTimePicker(
                              context: context,
                              initialTime: dueTime,
                              builder: (context, child) => MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  alwaysUse24HourFormat: false,
                                ),
                                child: child!,
                              ),
                            );
                            if (selected != null) {
                              setDialogState(() => dueTime = selected);
                            }
                          },
                          icon: const Icon(Icons.access_time_outlined),
                          label: Text(
                            'Time · ${formatTime(DateTime(2000, 1, 1, dueTime.hour, dueTime.minute))}',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: reason,
                          onChanged: (_) => setDialogState(() {}),
                          decoration:
                              const InputDecoration(labelText: 'Reason'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: instructions,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Doctor instructions',
                          ),
                        ),
                        if (!dueIsInFuture)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Choose a future date and time.',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: reason.text.trim().isEmpty || !dueIsInFuture
                        ? null
                        : () => Navigator.pop(dialogContext, true),
                    child: const Text('Schedule'),
                  ),
                ],
              );
            },
          ),
        ) ??
        false;
    if (ok) {
      try {
        final dueAtLocal = DateTime(
          dueDate.year,
          dueDate.month,
          dueDate.day,
          dueTime.hour,
          dueTime.minute,
        );
        await ApiClient.instance
            .post('/doctors/patients/$patientId/follow-ups', body: {
          'due_at': dueAtLocal.toUtc().toIso8601String(),
          'reason': reason.text.trim(),
          'instructions': instructions.text.trim().isEmpty
              ? null
              : instructions.text.trim(),
          'appointment_id': appointmentId,
          'consultation_id': consultationId,
          'prescription_id': prescriptionId,
        });
        notice('Follow-up scheduled.');
        await _refresh();
      } catch (e) {
        notice(e.toString());
      }
    }
    reason.dispose();
    instructions.dispose();
  }

  Future<void> updateAppointment(String id, String status) async {
    try {
      await ApiClient.instance
          .patch('/doctors/appointments/$id/status', body: {'status': status});
      notice('Appointment updated.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<void> confirmAttendance(String id, String status) async {
    try {
      await ApiClient.instance.patch('/doctors/appointments/$id/attendance',
          body: {'status': status});
      notice('Facility attendance recorded.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<void> rescheduleAppointment(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    final doctorId = item['doctor_id']?.toString();
    if (id == null || doctorId == null) {
      notice('Appointment details are incomplete.');
      return;
    }
    final current =
        DateTime.tryParse(item['scheduled_at']?.toString() ?? '')?.toLocal();
    final today = DateUtils.dateOnly(DateTime.now());
    final lastDay = today.add(const Duration(days: 90));
    final candidate = current != null && current.isAfter(DateTime.now())
        ? current.add(const Duration(days: 1))
        : today.add(const Duration(days: 1));
    var selectedDay =
        DateUtils.dateOnly(candidate.isAfter(lastDay) ? lastDay : candidate);
    DateTime? selectedSlot;
    var availability = availability0(doctorId, selectedDay);
    final slot = await showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Reschedule appointment'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final day = await showDatePicker(
                      context: context,
                      firstDate: today,
                      lastDate: lastDay,
                      initialDate: selectedDay,
                    );
                    if (!context.mounted || day == null) return;
                    setDialogState(() {
                      selectedDay = day;
                      selectedSlot = null;
                      availability = availability0(doctorId, day);
                    });
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('Date - ${formatDay(selectedDay)}'),
                ),
                FutureBuilder<_AppointmentAvailability>(
                  future: availability,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snapshot.hasError) {
                      return Text(snapshot.error.toString());
                    }
                    final value = snapshot.data;
                    if (value == null || value.availableSlots.isEmpty) {
                      return const Text('No available slots for this date.');
                    }
                    final booked = value.bookedSlots
                        .map((range) =>
                            '${formatTime(range.start)}-${formatTime(range.end)}')
                        .join(', ');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(booked.isEmpty
                            ? 'No booked slots.'
                            : 'Booked: $booked'),
                        DropdownButtonFormField<DateTime>(
                          value: selectedSlot,
                          decoration: const InputDecoration(
                              labelText: 'Available slot'),
                          items: value.availableSlots
                              .map((start) => DropdownMenuItem<DateTime>(
                                    value: start,
                                    child: Text(formatTime(start)),
                                  ))
                              .toList(),
                          onChanged: (value) =>
                              setDialogState(() => selectedSlot = value),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selectedSlot == null
                  ? null
                  : () => Navigator.pop(dialogContext, selectedSlot),
              child: const Text('Reschedule'),
            ),
          ],
        ),
      ),
    );
    if (slot == null) return;
    try {
      await ApiClient.instance.patch(
        '/doctors/appointments/$id/reschedule',
        body: {'scheduled_at': formatWithTimezone(slot)},
      );
      notice('Appointment rescheduled.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<void> reportPatientAttendance(String id, bool attended) async {
    try {
      await ApiClient.instance.post(
        '/patients/me/appointments/$id/attendance',
        body: {'attended': attended},
      );
      notice('Your attendance report was saved for facility review.');
      await _refresh();
    } catch (e) {
      notice(e.toString());
    }
  }

  Future<void> consult(String appointmentId) async {
    final c = List.generate(3, (_) => TextEditingController());
    final ok = await formDialog(
        'Create consultation',
        c,
        ['Diagnosis', 'Treatment plan', 'Clinical notes (optional)'],
        'Save consultation');
    if (ok) {
      try {
        final result = await ApiClient.instance
            .post('/doctors/appointments/$appointmentId/consultation', body: {
          'diagnosis': c[0].text.trim(),
          'treatment_plan': c[1].text.trim(),
          'notes': c[2].text.trim().isEmpty ? null : c[2].text.trim()
        });
        notice('Consultation saved.');
        final consultationId = result['id']?.toString();
        final patientId = result['patient_id']?.toString();
        if (consultationId != null) {
          final prescriptionId = await createPrescription(consultationId);
          if (prescriptionId != null && patientId != null && mounted) {
            final scheduleFollowUp = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Schedule a follow-up?'),
                    content: const Text(
                      'The follow-up will be linked to this consultation and prescription.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Not now'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Schedule'),
                      ),
                    ],
                  ),
                ) ??
                false;
            if (scheduleFollowUp && mounted) {
              await createFollowUp(
                patientId,
                appointmentId: appointmentId,
                consultationId: consultationId,
                prescriptionId: prescriptionId,
              );
            }
          }
        }
        await _refresh();
      } catch (e) {
        notice(e.toString());
      }
    }
    for (final x in c) {
      x.dispose();
    }
  }

  Future<String?> createPrescription(String consultationId) async {
    final c = List.generate(5, (_) => TextEditingController());
    String? prescriptionId;
    final ok = await formDialog(
        'Add prescription item',
        c,
        [
          'Medicine name',
          'Dosage',
          'Frequency',
          'Duration',
          'Instructions (optional)'
        ],
        'Create prescription');
    if (ok) {
      try {
        final prescription = await ApiClient.instance
            .post('/doctors/consultations/$consultationId/prescription', body: {
          'items': [
            {
              'medicine_name': c[0].text.trim(),
              'dosage': c[1].text.trim(),
              'frequency': c[2].text.trim(),
              'duration': c[3].text.trim(),
              'instructions': c[4].text.trim().isEmpty ? null : c[4].text.trim()
            }
          ]
        });
        prescriptionId = prescription['id']?.toString();
        if (prescriptionId != null && mounted) {
          final finalize = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                      title: const Text('Finalize prescription?'),
                      content: const Text(
                          'Finalizing makes this prescription an issued clinical record.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Keep draft')),
                        ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Finalize'))
                      ]));
          if (finalize == true) {
            await ApiClient.instance
                .post('/doctors/prescriptions/$prescriptionId/finalize');
          }
        }
        notice('Prescription saved.');
      } catch (e) {
        notice(e.toString());
      }
    }
    for (final x in c) {
      x.dispose();
    }
    return prescriptionId;
  }

  Future<void> grantDoctorAccess() async {
    if (_loadingGrantCandidates || _submittingGrant) return;
    setState(() => _loadingGrantCandidates = true);
    late final List<AdminAccountOption> patients;
    late final List<AdminAccountOption> doctors;
    try {
      final users = await Future.wait<List<dynamic>>([
        ApiClient.instance.getList(
          '/admin/users',
          query: const {'role': 'PATIENT'},
        ),
        ApiClient.instance.getList(
          '/admin/users',
          query: const {'role': 'DOCTOR'},
        ),
      ]);
      patients = adminAccountOptions(
        users[0],
        profileKey: 'patient_profile',
        codeKey: 'patient_code',
      );
      doctors = adminAccountOptions(
        users[1],
        profileKey: 'doctor_profile',
        codeKey: 'doctor_code',
      );
    } catch (error) {
      if (mounted) {
        notice('Unable to load patient and doctor accounts: $error');
      }
      return;
    } finally {
      if (mounted) setState(() => _loadingGrantCandidates = false);
    }

    if (!mounted) return;
    if (patients.isEmpty || doctors.isEmpty) {
      notice(
        patients.isEmpty
            ? 'No patient accounts were returned by the backend.'
            : 'No doctor accounts were returned by the backend.',
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final expiry = TextEditingController();
    AdminAccountOption? patient;
    AdminAccountOption? doctor;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Grant doctor access'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Choose real patient and doctor accounts. The backend rechecks active consent and doctor eligibility before creating a grant.',
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    AdminAccountAutocomplete(
                      options: patients,
                      label: 'a patient',
                      onSelected: (value) =>
                          setDialogState(() => patient = value),
                    ),
                    const SizedBox(height: 12),
                    AdminAccountAutocomplete(
                      options: doctors,
                      label: 'a doctor',
                      onSelected: (value) =>
                          setDialogState(() => doctor = value),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: expiry,
                      decoration: const InputDecoration(
                        labelText: 'Expiry date and time (optional)',
                        hintText: '2026-12-31T23:59:00Z',
                        helperText:
                            'Use a future ISO-8601 timestamp with timezone.',
                      ),
                      validator: (value) {
                        final input = value?.trim() ?? '';
                        if (input.isEmpty) return null;
                        final parsed = DateTime.tryParse(input);
                        if (parsed == null ||
                            !parsed.isUtc ||
                            !parsed.isAfter(DateTime.now().toUtc())) {
                          return 'Enter a future timezone-aware timestamp.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Candidates come from the backend’s latest 500 matching accounts.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final valid = formKey.currentState?.validate() ?? false;
                if (!valid) return;
                if (patient == null || doctor == null) {
                  formKey.currentState?.validate();
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('Review and grant'),
            ),
          ],
        ),
      ),
    );
    final selectedPatientId = patient?.id;
    final selectedDoctorId = doctor?.id;
    if (confirmed == true &&
        selectedPatientId != null &&
        selectedDoctorId != null &&
        mounted) {
      final expiryText = expiry.text.trim();
      setState(() => _submittingGrant = true);
      try {
        await ApiClient.instance.post(
          '/admin/patients/$selectedPatientId/doctor-access',
          body: {
            'doctor_id': selectedDoctorId,
            'expires_at': expiryText.isEmpty ? null : expiryText,
          },
        );
        notice('Doctor access granted.');
        await _refresh();
      } catch (error) {
        notice(error.toString());
      } finally {
        if (mounted) setState(() => _submittingGrant = false);
      }
    }
    expiry.dispose();
  }

  List<AdminAccountOption> adminAccountOptions(
    List<dynamic> records, {
    required String profileKey,
    required String codeKey,
  }) {
    final options = <AdminAccountOption>[];
    for (final record in records.whereType<Map>()) {
      final profile = record[profileKey];
      if (profile is! Map || profile['id'] == null) continue;
      final name = record['full_name']?.toString().trim();
      final code = profile[codeKey]?.toString();
      final phone = record['phone']?.toString();
      options.add(
        AdminAccountOption(
          id: profile['id'].toString(),
          name: name == null || name.isEmpty ? 'Account holder' : name,
          reference: [
            if (code != null && code.isNotEmpty) code,
            if (phone != null && phone.isNotEmpty) phone,
          ].join(' · '),
        ),
      );
    }
    options
        .sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return options;
  }

  Future<void> createStaff(String kind) async {
    final c = List.generate(
        kind == 'admin'
            ? 3
            : kind == 'doctor'
                ? 8
                : 3,
        (_) => TextEditingController());
    final labels = kind == 'admin'
        ? ['Full name', 'Phone', 'Email (optional)']
        : kind == 'doctor'
            ? [
                'Full name',
                'Phone',
                'Email (optional)',
                'Qualification',
                'Specialization',
                'Registration number',
                'Hospital / clinic name (optional)',
                'Hospital / clinic address (optional)',
              ]
            : ['Full name', 'Phone', 'Email (optional)'];
    LocationSelection? selectedLocation;
    String? qualificationSelection;
    String? specializationSelection;
    final title = kind == 'doctor'
        ? doctorProfessionalLabel('Create doctor', widget.languageCode)
        : 'Create ${kind == 'admin' ? 'Admin' : 'ASHA worker'}';
    final bool ok;
    if (kind == 'asha') {
      ok = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => StatefulBuilder(
              builder: (dialogContext, setDialogState) => AlertDialog(
                title: Text(
                  title,
                  style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                content: SizedBox(
                  width: 480,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: _dialogContentMaxHeight(dialogContext),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _DialogSectionHeading(
                            title: 'Personal Information',
                            languageCode: widget.languageCode,
                          ),
                          const SizedBox(height: 12),
                          for (var index = 0; index < c.length; index++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextField(
                                controller: c[index],
                                decoration: InputDecoration(
                                  labelText: labels[index],
                                ),
                              ),
                            ),
                          const Divider(height: 28),
                          _DialogSectionHeading(
                            title: 'Assigned Location',
                            languageCode: widget.languageCode,
                          ),
                          const SizedBox(height: 12),
                          LocationSelector(
                            languageCode: widget.languageCode,
                            onChanged: (value) => setDialogState(
                              () => selectedLocation = value,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                actionsAlignment: MainAxisAlignment.end,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Create'),
                  ),
                ],
              ),
            ),
          ) ??
          false;
    } else if (kind == 'doctor') {
      final formKey = GlobalKey<FormState>();
      ok = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => StatefulBuilder(
              builder: (dialogContext, setDialogState) => AlertDialog(
                title: Text(title),
                content: SizedBox(
                  width: 480,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: _dialogContentMaxHeight(dialogContext),
                    ),
                    child: Form(
                      key: formKey,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _DialogSectionHeading(
                              title: 'Personal Information',
                              languageCode: widget.languageCode,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[0],
                              maxLength: 150,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Full name',
                                  widget.languageCode,
                                ),
                              ),
                              validator: (value) =>
                                  (value?.trim().length ?? 0) >= 2
                                      ? null
                                      : doctorProfessionalLabel(
                                          'Enter a valid full name.',
                                          widget.languageCode,
                                        ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[1],
                              maxLength: 10,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Phone',
                                  widget.languageCode,
                                ),
                              ),
                              validator: (value) =>
                                  RegExp(r'^\d{10}$').hasMatch(
                                value?.trim() ?? '',
                              )
                                      ? null
                                      : doctorProfessionalLabel(
                                          'Enter a valid 10-digit phone number.',
                                          widget.languageCode,
                                        ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[2],
                              maxLength: 255,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Email (optional)',
                                  widget.languageCode,
                                ),
                              ),
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                if (email.isEmpty ||
                                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                        .hasMatch(email)) {
                                  return null;
                                }
                                return doctorProfessionalLabel(
                                  'Enter a valid email address or leave it blank.',
                                  widget.languageCode,
                                );
                              },
                            ),
                            const Divider(height: 28),
                            _DialogSectionHeading(
                              title: 'Professional Information',
                              languageCode: widget.languageCode,
                            ),
                            const SizedBox(height: 12),
                            DoctorProfessionalFields(
                              qualification: qualificationSelection,
                              specialization: specializationSelection,
                              qualificationOtherController: c[3],
                              specializationOtherController: c[4],
                              languageCode: widget.languageCode,
                              onQualificationChanged: (value) => setDialogState(
                                () => qualificationSelection = value,
                              ),
                              onSpecializationChanged: (value) =>
                                  setDialogState(
                                () => specializationSelection = value,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[5],
                              maxLength: 100,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Medical registration number',
                                  widget.languageCode,
                                ),
                              ),
                              validator: (value) =>
                                  value?.trim().isNotEmpty == true
                                      ? null
                                      : doctorProfessionalLabel(
                                          'Enter the medical registration number.',
                                          widget.languageCode,
                                        ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[6],
                              maxLength: 200,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Hospital / clinic name (optional)',
                                  widget.languageCode,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: c[7],
                              maxLength: 300,
                              decoration: InputDecoration(
                                labelText: doctorProfessionalLabel(
                                  'Hospital / clinic address (optional)',
                                  widget.languageCode,
                                ),
                              ),
                            ),
                            const Divider(height: 28),
                            _DialogSectionHeading(
                              title: 'Location (optional)',
                              languageCode: widget.languageCode,
                            ),
                            const SizedBox(height: 12),
                            LocationSelector(
                              languageCode: widget.languageCode,
                              onChanged: (value) => setDialogState(
                                () => selectedLocation = value,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: Text(
                      doctorProfessionalLabel(
                        'Cancel',
                        widget.languageCode,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: () {
                      if (formKey.currentState?.validate() == true) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                    child: Text(
                      doctorProfessionalLabel(
                        'Create',
                        widget.languageCode,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ) ??
          false;
    } else {
      ok = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => StatefulBuilder(
              builder: (dialogContext, setDialogState) => AlertDialog(
                title: Text(
                  title,
                  style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                content: SizedBox(
                  width: 480,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: _dialogContentMaxHeight(dialogContext),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _DialogSectionHeading(
                            title: 'Personal Information',
                            languageCode: widget.languageCode,
                          ),
                          const SizedBox(height: 12),
                          for (var index = 0; index < c.length; index++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TextField(
                                controller: c[index],
                                decoration: InputDecoration(
                                  labelText: labels[index],
                                ),
                              ),
                            ),
                          const Divider(height: 28),
                          _DialogSectionHeading(
                            title: 'Location (optional)',
                            languageCode: widget.languageCode,
                          ),
                          const SizedBox(height: 12),
                          LocationSelector(
                            languageCode: widget.languageCode,
                            onChanged: (value) => setDialogState(
                              () => selectedLocation = value,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                actionsAlignment: MainAxisAlignment.end,
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Create'),
                  ),
                ],
              ),
            ),
          ) ??
          false;
    }
    if (ok) {
      final qualification = qualificationSelection == 'Other'
          ? c[3].text.trim()
          : qualificationSelection ?? '';
      final specialization = specializationSelection == 'Other'
          ? c[4].text.trim()
          : specializationSelection ?? '';
      final validationError = validateStaffFields(
        kind,
        c,
        selectedLocation,
        qualification: qualification,
        specialization: specialization,
      );
      if (validationError != null) {
        notice(validationError);
        for (final x in c) {
          x.dispose();
        }
        return;
      }
      final body = kind == 'admin'
          ? {
              'full_name': c[0].text.trim(),
              'phone': c[1].text.trim(),
              if (c[2].text.trim().isNotEmpty) 'email': c[2].text.trim(),
              if (selectedLocation != null) ...selectedLocation!.toApiFields(),
            }
          : kind == 'doctor'
              ? {
                  'full_name': c[0].text.trim(),
                  'phone': c[1].text.trim(),
                  if (c[2].text.trim().isNotEmpty) 'email': c[2].text.trim(),
                  'qualification': qualification,
                  'specialization': specialization,
                  'registration_number': c[5].text.trim(),
                  if (c[6].text.trim().isNotEmpty)
                    'facility_name': c[6].text.trim(),
                  if (c[7].text.trim().isNotEmpty)
                    'facility_address': c[7].text.trim()
                  else if (selectedLocation?.hasTextLocation == true)
                    'facility_address': [
                      selectedLocation!.villageName,
                      selectedLocation!.districtName,
                      selectedLocation!.stateName,
                    ]
                        .whereType<String>()
                        .where((s) => s.trim().isNotEmpty)
                        .join(', '),
                  if (selectedLocation != null)
                    ...selectedLocation!.toApiFields(),
                }
              : {
                  'full_name': c[0].text.trim(),
                  'phone': c[1].text.trim(),
                  if (c[2].text.trim().isNotEmpty) 'email': c[2].text.trim(),
                  ...selectedLocation!.toApiFields(),
                  if (!selectedLocation!.isComplete) 'custom_location': true,
                };
      if (_creatingStaffKind != null) {
        notice('Another account creation is already in progress.');
      } else {
        setState(() => _creatingStaffKind = kind);
        try {
          final created = await ApiClient.instance.post(
              kind == 'admin'
                  ? '/admin/admins'
                  : kind == 'doctor'
                      ? '/admin/doctors'
                      : '/admin/asha-workers',
              body: body);
          final activation = created['activation'] is Map
              ? Map<String, dynamic>.from(created['activation'] as Map)
              : <String, dynamic>{
                  'token': created['activation_token'],
                  'expires_at': null,
                };
          final account = created['account'] is Map
              ? Map<String, dynamic>.from(created['account'] as Map)
              : created;
          if (activation['token'] is String) {
            await showActivationTokenDialog(
              fullName: account['name']?.toString() ?? c[0].text.trim(),
              role: kind == 'admin'
                  ? 'Administrator'
                  : kind == 'doctor'
                      ? 'Doctor'
                      : 'ASHA worker',
              phone: account['phone']?.toString() ?? c[1].text.trim(),
              token: activation['token'].toString(),
              expiresAt: activation['expires_at'],
            );
          } else {
            notice(
                'The account was created, but activation details were not returned. Contact an administrator before sharing account instructions.');
          }
          await _refresh();
        } catch (e) {
          notice(e.toString());
        } finally {
          if (mounted) setState(() => _creatingStaffKind = null);
        }
      }
    }
    for (final x in c) {
      x.dispose();
    }
  }

  String? validateStaffFields(
    String kind,
    List<TextEditingController> fields,
    LocationSelection? location, {
    String? qualification,
    String? specialization,
  }) {
    if (fields.length < 3) {
      return 'Complete the required account details.';
    }
    if (fields[0].text.trim().length < 2) {
      return 'Enter a valid full name.';
    }
    if (!RegExp(r'^\d{10,15}$').hasMatch(fields[1].text.trim())) {
      return 'Enter a valid 10–15 digit phone number.';
    }
    final email = fields[2].text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address or leave it blank.';
    }
    if (kind == 'admin') return null;
    if (kind == 'asha') {
      return location?.isUsable == true
          ? null
          : 'Select or enter the ASHA service-area state, district and village.';
    }
    if (kind == 'doctor') {
      return (qualification?.isNotEmpty == true &&
              specialization?.isNotEmpty == true &&
              fields[5].text.trim().isNotEmpty)
          ? null
          : 'Complete the doctor qualification, specialization and registration fields.';
    }
    return null;
  }

  Future<void> regenerateAdminActivation(Map<String, dynamic> item) async {
    final userId = item['id']?.toString();
    if (userId == null || _busyAdminUserActions.contains(userId)) return;
    setState(() => _busyAdminUserActions.add(userId));
    try {
      final response =
          await ApiClient.instance.post('/admin/users/$userId/activation');
      final activation =
          Map<String, dynamic>.from(response['activation'] as Map);
      await showActivationTokenDialog(
        fullName: item['full_name']?.toString() ?? 'Account holder',
        role: item['role']?.toString() ?? 'Account',
        phone: item['phone']?.toString() ?? '',
        token: activation['token'].toString(),
        expiresAt: activation['expires_at'],
      );
      await _refresh();
    } catch (e) {
      notice('Unable to regenerate activation token: $e');
    } finally {
      if (mounted) {
        setState(() => _busyAdminUserActions.remove(userId));
      }
    }
  }

  Future<void> regeneratePatientActivation(Map<String, dynamic> item) async {
    try {
      final response = await ApiClient.instance
          .post('/asha/patients/${item['id']}/activation');
      final activation =
          Map<String, dynamic>.from(response['activation'] as Map);
      await showActivationTokenDialog(
        fullName: item['full_name']?.toString() ?? 'Patient',
        role: 'Patient',
        phone: item['phone']?.toString() ?? '',
        patientId: item['id']?.toString(),
        token: activation['token'].toString(),
        expiresAt: activation['expires_at'],
      );
      await _refresh();
    } catch (e) {
      notice('Unable to regenerate activation token: $e');
    }
  }

  Future<void> showActivationTokenDialog({
    required String fullName,
    required String role,
    required String phone,
    required String token,
    required dynamic expiresAt,
    String? patientId,
  }) async {
    final shareText = [
      'Chikitshaa account activation',
      'Name: $fullName',
      'Role: $role',
      if (phone.isNotEmpty) 'Phone: $phone',
      if (patientId != null) 'Patient ID: $patientId',
      'Activation token: $token',
      if (expiresAt != null) 'Expires: ${_formatApiDate(expiresAt)}',
      'Use this one-time token to set your password.',
      'यह एक बार इस्तेमाल होने वाला टोकन है। इसका उपयोग पासवर्ड बनाने के लिए करें।',
    ].join('\n');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Account created successfully'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Name: $fullName'),
                Text('Role: $role'),
                if (phone.isNotEmpty) Text('Phone: $phone'),
                if (patientId != null) Text('Patient ID: $patientId'),
                if (expiresAt != null)
                  Text('Expires: ${_formatApiDate(expiresAt)}'),
                const SizedBox(height: 12),
                const Text(
                    'Share this one-time token with the account holder.'),
                const Text(
                    'खाता धारक के साथ यह एक बार इस्तेमाल होने वाला टोकन साझा करें।'),
                const SizedBox(height: 10),
                SelectableText(
                  token,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: token));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Activation token copied.')),
                );
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy token'),
          ),
          TextButton.icon(
            onPressed: () async {
              await Share.share(shareText);
            },
            icon: const Icon(Icons.share_outlined),
            label: const Text('Share token'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_t(message))));
    }
  }

  void _notice(String message) => notice(message);

  String _pretty(String key) {
    final label = key
        .replaceAllMapped(RegExp(r'^(patient|doctor|worker)_code$'), (match) {
          return switch (match[1]) {
            'patient' => 'Patient ID',
            'doctor' => 'Doctor ID',
            'worker' => 'ASHA ID',
            _ => key,
          };
        })
        .replaceAll('registered_by_name', 'registered by ASHA worker')
        .replaceAll('registered_by_worker_code', 'ASHA worker ID')
        .replaceAll('_', ' ')
        .split(' ')
        .map((s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');
    return _t(label);
  }

  bool isInternalIdentifier(Object? key) {
    final value = key?.toString() ?? '';
    return value == 'id' || value.endsWith('_id');
  }

  (String, String)? recordIdentifier(Map<String, dynamic> record) {
    for (final field in [
      ('patient_code', 'Patient ID'),
      ('doctor_code', 'Doctor ID'),
      ('worker_code', 'ASHA ID'),
    ]) {
      final value = record[field.$1]?.toString();
      if (value != null && value.isNotEmpty) return (field.$2, value);
    }
    for (final profileField in [
      ('patient_profile', 'patient_code', 'Patient ID'),
      ('doctor_profile', 'doctor_code', 'Doctor ID'),
      ('asha_profile', 'worker_code', 'ASHA ID'),
    ]) {
      final profile = record[profileField.$1];
      if (profile is Map) {
        final value = profile[profileField.$2]?.toString();
        if (value != null && value.isNotEmpty) {
          return (profileField.$3, value);
        }
      }
    }
    return null;
  }

  String displayValue(String key, dynamic value) {
    if (value is Map) {
      return value.entries
          .where((entry) => !isInternalIdentifier(entry.key))
          .map((entry) =>
              '${_pretty(entry.key.toString())}: ${displayValue(entry.key.toString(), entry.value)}')
          .join(', ');
    }
    if (value is List) return value.map((item) => item.toString()).join(', ');
    if (key == 'account_status' || key == 'activation_status') {
      return switch (value?.toString()) {
        'PENDING_ACTIVATION' => 'Pending Activation',
        'ACTIVATION_EXPIRED' => 'Activation Expired',
        'ACTIVE' => 'Active',
        'DISABLED' => 'Disabled',
        _ => value.toString(),
      };
    }
    return value.toString();
  }
}

class _DialogSectionHeading extends StatelessWidget {
  const _DialogSectionHeading({
    required this.title,
    required this.languageCode,
  });

  final String title;
  final String languageCode;

  @override
  Widget build(BuildContext context) => Text(
        patientTranslation(title, languageCode),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.navy,
              fontWeight: FontWeight.w700,
            ),
      );
}
