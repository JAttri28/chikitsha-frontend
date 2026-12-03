import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/patient_localization.dart';
import 'fallback_locations.dart';

@immutable
class LocationSelection {
  const LocationSelection({
    this.stateCode,
    this.stateName,
    this.districtCode,
    this.districtName,
    this.subdistrictCode,
    this.subdistrictName,
    this.villageCode,
    this.villageName,
  });

  final String? stateCode;
  final String? stateName;
  final String? districtCode;
  final String? districtName;
  final String? subdistrictCode;
  final String? subdistrictName;
  final String? villageCode;
  final String? villageName;

  bool get isComplete =>
      stateCode != null &&
      !FallbackLocations.isFallbackCode(stateCode) &&
      districtCode != null &&
      !FallbackLocations.isFallbackCode(districtCode) &&
      subdistrictCode != null &&
      !FallbackLocations.isFallbackCode(subdistrictCode) &&
      villageCode != null &&
      !FallbackLocations.isFallbackCode(villageCode);

  bool get hasTextLocation =>
      (stateName?.trim().isNotEmpty ?? false) &&
      (districtName?.trim().isNotEmpty ?? false) &&
      (villageName?.trim().isNotEmpty ?? false);

  bool get isUsable => isComplete || hasTextLocation;

  Map<String, String> toApiFields() => {
        if (stateCode != null && !FallbackLocations.isFallbackCode(stateCode))
          'state_lgd_code': stateCode!,
        if (districtCode != null &&
            !FallbackLocations.isFallbackCode(districtCode))
          'district_lgd_code': districtCode!,
        if (subdistrictCode != null &&
            !FallbackLocations.isFallbackCode(subdistrictCode))
          'subdistrict_lgd_code': subdistrictCode!,
        if (villageCode != null && !FallbackLocations.isFallbackCode(villageCode))
          'village_lgd_code': villageCode!,
        if (stateName != null && stateName!.trim().isNotEmpty)
          'state': stateName!.trim(),
        if (districtName != null && districtName!.trim().isNotEmpty)
          'district': districtName!.trim(),
        if (villageName != null && villageName!.trim().isNotEmpty)
          'village': villageName!.trim(),
      };
}

class LocationSelector extends StatefulWidget {
  const LocationSelector({
    super.key,
    required this.onChanged,
    this.initialValue,
    this.apiClient,
    this.languageCode = 'en',
  });

  final ValueChanged<LocationSelection> onChanged;
  final LocationSelection? initialValue;
  final ApiClient? apiClient;
  final String languageCode;

  @override
  State<LocationSelector> createState() => _LocationSelectorState();
}

class _LocationSelectorState extends State<LocationSelector> {
  late final ApiClient _api = widget.apiClient ?? ApiClient.instance;
  late LocationSelection _selection =
      widget.initialValue ?? const LocationSelection();
  final _stateFocusNode = FocusNode(debugLabel: 'Select state');
  final _districtFocusNode = FocusNode(debugLabel: 'Select district');
  final _subdistrictFocusNode = FocusNode(debugLabel: 'Select sub-district');
  final _villageFocusNode = FocusNode(debugLabel: 'Select village');
  List<_LocationOption> _states = [];
  List<_LocationOption> _districts = [];
  List<_LocationOption> _subdistricts = [];
  bool _loadingStates = true;
  bool _loadingDistricts = false;
  bool _loadingSubdistricts = false;
  String? _statesError;
  String? _districtsError;
  String? _subdistrictsError;
  int _statesRequestId = 0;
  int _districtsRequestId = 0;
  int _subdistrictsRequestId = 0;

  String _t(String value) => patientTranslation(value, widget.languageCode);

  @override
  void initState() {
    super.initState();
    unawaited(_loadStates(restore: true));
  }

  Future<void> _loadStates({bool restore = false}) async {
    final requestId = ++_statesRequestId;
    setState(() {
      _loadingStates = true;
      _statesError = null;
    });
    try {
      final fetched = await _fetchOptions('/locations/states');
      final options = fetched.isNotEmpty
          ? fetched
          : FallbackLocations.states
              .map(
                (name) => _LocationOption(
                  code: FallbackLocations.makeCode(name),
                  name: name,
                ),
              )
              .toList();
      if (!mounted || requestId != _statesRequestId) return;
      setState(() {
        _states = options;
        _loadingStates = false;
        if (restore) {
          _selection = _restoreOption(
            _selection.stateCode,
            _selection.stateName,
            options,
            (item) => _selection = LocationSelection(
              stateCode: item.code,
              stateName: item.name,
              districtCode: _selection.districtCode,
              districtName: _selection.districtName,
              subdistrictCode: _selection.subdistrictCode,
              subdistrictName: _selection.subdistrictName,
              villageCode: _selection.villageCode,
              villageName: _selection.villageName,
            ),
          );
        }
      });
      if (restore && _selection.stateCode != null) {
        await _loadDistricts(restore: true);
      }
    } catch (error) {
      if (!mounted || requestId != _statesRequestId) return;
      setState(() {
        _loadingStates = false;
        _statesError = error.toString();
      });
    }
  }

  LocationSelection _restoreOption(
    String? code,
    String? name,
    List<_LocationOption> options,
    void Function(_LocationOption) assign,
  ) {
    if (code == null) return _selection;
    final match = options.where((option) => option.code == code).firstOrNull;
    if (match != null) {
      assign(match);
    } else if (name != null) {
      return _selection;
    }
    return _selection;
  }

  Future<void> _loadDistricts({bool restore = false}) async {
    final parentCode = _selection.stateCode;
    if (parentCode == null) return;
    if (FallbackLocations.isFallbackCode(parentCode)) {
      final fallback = FallbackLocations.districtsForState(_selection.stateName)
          .map(
            (name) => _LocationOption(
              code: FallbackLocations.makeCode(name),
              name: name,
            ),
          )
          .toList();
      setState(() {
        _districts = fallback;
        _loadingDistricts = false;
        _districtsError = null;
      });
      return;
    }
    final requestId = ++_districtsRequestId;
    setState(() {
      _loadingDistricts = true;
      _districtsError = null;
    });
    try {
      final fetched = await _fetchOptions(
        '/locations/districts',
        query: {'state_code': parentCode},
      );
      final options = fetched.isNotEmpty
          ? fetched
          : FallbackLocations.districtsForState(_selection.stateName)
              .map(
                (name) => _LocationOption(
                  code: FallbackLocations.makeCode(name),
                  name: name,
                ),
              )
              .toList();
      if (!mounted ||
          requestId != _districtsRequestId ||
          parentCode != _selection.stateCode) {
        return;
      }
      setState(() {
        _districts = options;
        _loadingDistricts = false;
        if (restore) {
          final match = options
              .where((option) => option.code == _selection.districtCode)
              .firstOrNull;
          if (match != null) {
            _selection = LocationSelection(
              stateCode: _selection.stateCode,
              stateName: _selection.stateName,
              districtCode: match.code,
              districtName: match.name,
              subdistrictCode: _selection.subdistrictCode,
              subdistrictName: _selection.subdistrictName,
              villageCode: _selection.villageCode,
              villageName: _selection.villageName,
            );
          }
        }
      });
      if (restore && _selection.districtCode != null) {
        await _loadSubdistricts(restore: true);
      }
    } catch (error) {
      if (!mounted || requestId != _districtsRequestId) return;
      setState(() {
        _loadingDistricts = false;
        _districtsError = error.toString();
      });
    }
  }

  Future<void> _loadSubdistricts({bool restore = false}) async {
    final parentCode = _selection.districtCode;
    if (parentCode == null) return;
    final requestId = ++_subdistrictsRequestId;
    setState(() {
      _loadingSubdistricts = true;
      _subdistrictsError = null;
    });
    try {
      final options = await _fetchOptions(
        '/locations/subdistricts',
        query: {'district_code': parentCode},
      );
      if (!mounted ||
          requestId != _subdistrictsRequestId ||
          parentCode != _selection.districtCode) {
        return;
      }
      setState(() {
        _subdistricts = options;
        _loadingSubdistricts = false;
        if (restore) {
          final match = options
              .where((option) => option.code == _selection.subdistrictCode)
              .firstOrNull;
          if (match != null) {
            _selection = LocationSelection(
              stateCode: _selection.stateCode,
              stateName: _selection.stateName,
              districtCode: _selection.districtCode,
              districtName: _selection.districtName,
              subdistrictCode: match.code,
              subdistrictName: match.name,
              villageCode: _selection.villageCode,
              villageName: _selection.villageName,
            );
          }
        }
      });
    } catch (error) {
      if (!mounted || requestId != _subdistrictsRequestId) return;
      setState(() {
        _loadingSubdistricts = false;
        _subdistrictsError = error.toString();
      });
    }
  }

  Future<List<_LocationOption>> _fetchOptions(
    String path, {
    Map<String, String>? query,
  }) async {
    final values = await _api.getList(path, query: query);
    return values
        .whereType<Map>()
        .map(
          (item) => _LocationOption(
            code: item['lgd_code'].toString(),
            name: item['name'].toString(),
          ),
        )
        .toList();
  }

  Future<void> _chooseState() async {
    final choice = await _showPicker(
      title: _t('Choose state'),
      options: _states,
      selectedCode: _selection.stateCode,
      contextPath: const [],
      allowCustomEntry: true,
    );
    if (choice == null) return;
    final isCustom = choice.code.isEmpty;
    if (!isCustom && choice.code == _selection.stateCode) return;
    if (isCustom && choice.name == _selection.stateName && _selection.stateCode == null) return;
    _districtsRequestId++;
    _subdistrictsRequestId++;
    setState(() {
      _selection = LocationSelection(
        stateCode: isCustom ? null : choice.code,
        stateName: choice.name,
      );
      _districts = [];
      _subdistricts = [];
      _loadingDistricts = false;
      _loadingSubdistricts = false;
      _districtsError = null;
      _subdistrictsError = null;
    });
    widget.onChanged(_selection);
    if (!isCustom) {
      await _loadDistricts();
    }
  }

  Future<void> _chooseDistrict() async {
    final choice = await _showPicker(
      title: _t('Choose district'),
      options: _districts,
      selectedCode: _selection.districtCode,
      contextPath: _pathNames.take(1).toList(),
      allowCustomEntry: true,
    );
    if (choice == null) return;
    final isCustom = choice.code.isEmpty;
    if (!isCustom && choice.code == _selection.districtCode) return;
    if (isCustom && choice.name == _selection.districtName && _selection.districtCode == null) return;
    _subdistrictsRequestId++;
    setState(() {
      _selection = LocationSelection(
        stateCode: _selection.stateCode,
        stateName: _selection.stateName,
        districtCode: isCustom ? null : choice.code,
        districtName: choice.name,
      );
      _subdistricts = [];
      _loadingSubdistricts = false;
      _subdistrictsError = null;
    });
    widget.onChanged(_selection);
    if (!isCustom &&
        _selection.stateCode != null &&
        !FallbackLocations.isFallbackCode(_selection.stateCode)) {
      await _loadSubdistricts();
    }
  }

  Future<void> _chooseSubdistrict() async {
    final choice = await _showPicker(
      title: _t('Choose sub-district'),
      options: _subdistricts,
      selectedCode: _selection.subdistrictCode,
      contextPath: _pathNames.take(2).toList(),
    );
    if (choice == null || choice.code == _selection.subdistrictCode) return;
    setState(() {
      _selection = LocationSelection(
        stateCode: _selection.stateCode,
        stateName: _selection.stateName,
        districtCode: _selection.districtCode,
        districtName: _selection.districtName,
        subdistrictCode: choice.code,
        subdistrictName: choice.name,
      );
    });
    widget.onChanged(_selection);
  }

  Future<_LocationOption?> _showPicker({
    required String title,
    required List<_LocationOption> options,
    required String? selectedCode,
    required List<String> contextPath,
    bool allowCustomEntry = false,
  }) =>
      showDialog<_LocationOption>(
        context: context,
        builder: (_) => _LocationPickerDialog(
          title: title,
          options: options,
          selectedCode: selectedCode,
          contextPath: contextPath,
          translate: _t,
          allowCustomEntry: allowCustomEntry,
        ),
      );

  Future<void> _chooseVillage() async {
    final _LocationOption? choice;
    if (_selection.subdistrictCode != null &&
        !FallbackLocations.isFallbackCode(_selection.subdistrictCode) &&
        _selection.stateCode != null &&
        !FallbackLocations.isFallbackCode(_selection.stateCode) &&
        _selection.districtCode != null &&
        !FallbackLocations.isFallbackCode(_selection.districtCode)) {
      choice = await showDialog<_LocationOption>(
        context: context,
        builder: (context) => _VillageSearchDialog(
          api: _api,
          subdistrictCode: _selection.subdistrictCode!,
          stateCode: _selection.stateCode!,
          districtCode: _selection.districtCode!,
          contextPath: _pathNames.take(3).toList(),
          selectedCode: _selection.villageCode,
          translate: _t,
          onRequestSubmitted: () {
            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(content: Text(_t('Missing village request submitted'))),
            );
          },
        ),
      );
    } else {
      final fallbackVillages =
          FallbackLocations.villagesForDistrict(_selection.districtName)
              .map(
                (name) => _LocationOption(
                  code: FallbackLocations.makeCode(name),
                  name: name,
                ),
              )
              .toList();
      choice = await _showPicker(
        title: _t('Choose or enter village'),
        options: fallbackVillages,
        selectedCode: _selection.villageCode,
        contextPath: _pathNames.take(2).toList(),
        allowCustomEntry: true,
      );
    }
    if (choice == null) return;
    final picked = choice;
    final isCustom = picked.code.isEmpty;
    setState(() {
      _selection = LocationSelection(
        stateCode: _selection.stateCode,
        stateName: _selection.stateName,
        districtCode: _selection.districtCode,
        districtName: _selection.districtName,
        subdistrictCode: _selection.subdistrictCode,
        subdistrictName: _selection.subdistrictName,
        villageCode: isCustom ? null : picked.code,
        villageName: picked.name,
      );
    });
    widget.onChanged(_selection);
  }

  List<String> get _pathNames => [
        _selection.stateName,
        _selection.districtName,
        _selection.subdistrictName,
        _selection.villageName,
      ].whereType<String>().where((name) => name.isNotEmpty).toList();

  Widget _selectorField({
    required String label,
    required String? value,
    required bool enabled,
    required bool loading,
    required String? error,
    required FocusNode focusNode,
    required VoidCallback onTap,
    required VoidCallback onRetry,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter):
                _OpenLocationSelectorIntent(),
            SingleActivator(LogicalKeyboardKey.space):
                _OpenLocationSelectorIntent(),
            SingleActivator(LogicalKeyboardKey.arrowDown):
                _OpenLocationSelectorIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              _OpenLocationSelectorIntent:
                  CallbackAction<_OpenLocationSelectorIntent>(
                onInvoke: (_) {
                  if (enabled && !loading) onTap();
                  return null;
                },
              ),
            },
            child: Focus(
              focusNode: focusNode,
              canRequestFocus: enabled && !loading,
              skipTraversal: !enabled || loading,
              child: Builder(
                builder: (context) {
                  final focused = Focus.of(context).hasFocus;
                  final available = enabled && !loading;
                  return Semantics(
                    button: true,
                    enabled: available,
                    label: '${_t(label)}: ${value ?? _t('Select a location')}',
                    hint: error != null
                        ? _t('Retry loading this location level')
                        : loading
                            ? _t('Locations are loading')
                            : available
                                ? _t('Open location selector')
                                : _t(
                                    'Choose the previous location level first',
                                  ),
                    child: ExcludeSemantics(
                      child: InkWell(
                        onTap: available ? onTap : null,
                        canRequestFocus: false,
                        borderRadius: BorderRadius.circular(14),
                        hoverColor: AppColors.teal.withValues(alpha: 0.04),
                        child: InputDecorator(
                          isFocused: focused,
                          decoration: InputDecoration(
                            labelText: _t(label),
                            enabled: enabled,
                            suffixIcon: loading
                                ? const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : const Icon(Icons.arrow_drop_down),
                          ),
                          child: Text(
                            value ?? _t('Select a location'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: enabled
                                  ? AppColors.ink
                                  : Theme.of(context).disabledColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (error != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  _t('Unable to load locations. Please retry.'),
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
              TextButton(
                onPressed: loading ? null : onRetry,
                child: Text(_t('Retry')),
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _selectorField(
          label: 'State / Union Territory',
          value: _selection.stateName,
          enabled: _statesError == null,
          loading: _loadingStates,
          error: _statesError,
          focusNode: _stateFocusNode,
          onTap: _chooseState,
          onRetry: _loadStates,
        ),
        const SizedBox(height: 10),
        _selectorField(
          label: 'District',
          value: _selection.districtName,
          enabled: (_selection.stateCode != null ||
                  (_selection.stateName?.trim().isNotEmpty ?? false)) &&
              !_loadingStates &&
              _districtsError == null,
          loading: _loadingDistricts,
          error: _districtsError,
          focusNode: _districtFocusNode,
          onTap: _chooseDistrict,
          onRetry: _loadDistricts,
        ),
        const SizedBox(height: 10),
        _selectorField(
          label: 'Block / Tehsil / Sub-district',
          value: _selection.subdistrictName,
          enabled: _selection.districtCode != null &&
              !FallbackLocations.isFallbackCode(_selection.districtCode) &&
              !_loadingStates &&
              !_loadingDistricts &&
              _subdistrictsError == null,
          loading: _loadingSubdistricts,
          error: _subdistrictsError,
          focusNode: _subdistrictFocusNode,
          onTap: _chooseSubdistrict,
          onRetry: _loadSubdistricts,
        ),
        const SizedBox(height: 10),
        _selectorField(
          label: 'Village',
          value: _selection.villageName,
          enabled: (_selection.subdistrictCode != null ||
                  (_selection.districtName?.trim().isNotEmpty ?? false)) &&
              !_loadingStates &&
              !_loadingDistricts &&
              !_loadingSubdistricts,
          loading: false,
          error: null,
          focusNode: _villageFocusNode,
          onTap: _chooseVillage,
          onRetry: _chooseVillage,
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight.isFinite && constraints.maxHeight < 560) {
          return SingleChildScrollView(child: content);
        }
        return content;
      },
    );
  }

  @override
  void dispose() {
    _stateFocusNode.dispose();
    _districtFocusNode.dispose();
    _subdistrictFocusNode.dispose();
    _villageFocusNode.dispose();
    super.dispose();
  }
}

class _LocationDialogFrame extends StatelessWidget {
  const _LocationDialogFrame({
    required this.title,
    required this.contextPath,
    required this.translate,
    required this.child,
  });

  final String title;
  final List<String> contextPath;
  final String Function(String) translate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final width = math.min(
      560.0,
      math.max(0.0, size.width - (size.width < 600 ? 24.0 : 48.0)),
    );
    final height = math.min(
      620.0,
      math.max(260.0, size.height - viewInsets.bottom - 48.0),
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Semantics(
        namesRoute: true,
        label: title,
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    IconButton(
                      tooltip: translate('Close'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                if (contextPath.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    contextPath.join(' / '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Expanded(child: child),
                const Divider(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(translate('Cancel')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationSearchField extends StatelessWidget {
  const _LocationSearchField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.translate,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final String Function(String) translate;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        key: const ValueKey('location-search'),
        controller: controller,
        focusNode: focusNode,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: translate(label),
          prefixIcon: const Icon(Icons.search),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: translate('Clear search'),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                    focusNode.requestFocus();
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
        onChanged: onChanged,
      );
}

class _OpenLocationSelectorIntent extends Intent {
  const _OpenLocationSelectorIntent();
}

class _MoveLocationFocusIntent extends Intent {
  const _MoveLocationFocusIntent(this.delta);

  final int delta;
}

class _LocationFocusBoundaryIntent extends Intent {
  const _LocationFocusBoundaryIntent({required this.last});

  final bool last;
}

class _SelectFocusedLocationIntent extends Intent {
  const _SelectFocusedLocationIntent();
}

class _DismissLocationIntent extends Intent {
  const _DismissLocationIntent();
}

class _LocationOptionList extends StatefulWidget {
  const _LocationOptionList({
    super.key,
    required this.options,
    required this.selectedCode,
    required this.searchFocusNode,
    required this.translate,
    required this.onSelected,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
  });

  final List<_LocationOption> options;
  final String? selectedCode;
  final FocusNode searchFocusNode;
  final String Function(String) translate;
  final ValueChanged<_LocationOption> onSelected;
  final bool hasMore;
  final bool loadingMore;
  final Future<void> Function()? onLoadMore;

  @override
  State<_LocationOptionList> createState() => _LocationOptionListState();
}

class _LocationOptionListState extends State<_LocationOptionList> {
  final Map<String, FocusNode> _focusNodes = {};
  final ScrollController _scrollController = ScrollController();
  static const double _optionExtent = 62;

  String? get _focusedCode {
    for (final entry in _focusNodes.entries) {
      if (entry.value.hasFocus) return entry.key;
    }
    return null;
  }

  FocusNode _nodeFor(_LocationOption option) => _focusNodes.putIfAbsent(
        option.code,
        () => FocusNode(debugLabel: 'Location option ${option.name}'),
      );

  @override
  void didUpdateWidget(covariant _LocationOptionList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final focusedCode = _focusedCode;
    if (focusedCode != null &&
        !widget.options.any((option) => option.code == focusedCode)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.searchFocusNode.requestFocus();
      });
    }
  }

  void focusFirst() => _focusAt(0);

  void _focusAt(int index) {
    if (widget.options.isEmpty) {
      widget.searchFocusNode.requestFocus();
      return;
    }
    final safeIndex = index < 0
        ? 0
        : (index >= widget.options.length ? widget.options.length - 1 : index);
    final node = _nodeFor(widget.options[safeIndex]);
    node.requestFocus();
    _keepOptionVisible(safeIndex);
  }

  void _keepOptionVisible(int index) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final itemTop = 2.0 + index * _optionExtent;
    final itemBottom = itemTop + _optionExtent;
    var targetOffset = position.pixels;
    if (itemTop < position.pixels) {
      targetOffset = itemTop;
    } else if (itemBottom > position.pixels + position.viewportDimension) {
      targetOffset = itemBottom - position.viewportDimension;
    }
    targetOffset = targetOffset
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((targetOffset - position.pixels).abs() > 0.5) {
      _scrollController.jumpTo(targetOffset);
    }
  }

  void _moveFocus(int delta) {
    final focusedCode = _focusedCode;
    final currentIndex =
        widget.options.indexWhere((option) => option.code == focusedCode);
    if (currentIndex < 0) {
      focusFirst();
      return;
    }
    final nextIndex = currentIndex + delta;
    if (nextIndex >= 0 && nextIndex < widget.options.length) {
      _focusAt(nextIndex);
    } else if (delta < 0 && currentIndex == 0) {
      widget.searchFocusNode.requestFocus();
    } else if (delta > 0 &&
        currentIndex == widget.options.length - 1 &&
        widget.hasMore &&
        !widget.loadingMore &&
        widget.onLoadMore != null) {
      unawaited(_loadMoreAndFocus());
    }
  }

  Future<void> _loadMoreAndFocus() async {
    final previousCount = widget.options.length;
    await widget.onLoadMore?.call();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (widget.options.length > previousCount) _focusAt(previousCount);
  }

  void _focusBoundary(bool last) {
    _focusAt(last ? widget.options.length - 1 : 0);
  }

  void _selectFocused() {
    final focusedCode = _focusedCode;
    if (focusedCode == null) return;
    final index =
        widget.options.indexWhere((option) => option.code == focusedCode);
    if (index >= 0) widget.onSelected(widget.options[index]);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowDown):
              _MoveLocationFocusIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp):
              _MoveLocationFocusIntent(-1),
          SingleActivator(LogicalKeyboardKey.home):
              _LocationFocusBoundaryIntent(last: false),
          SingleActivator(LogicalKeyboardKey.end):
              _LocationFocusBoundaryIntent(last: true),
          SingleActivator(LogicalKeyboardKey.enter):
              _SelectFocusedLocationIntent(),
          SingleActivator(LogicalKeyboardKey.space):
              _SelectFocusedLocationIntent(),
          SingleActivator(LogicalKeyboardKey.escape): _DismissLocationIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _MoveLocationFocusIntent: CallbackAction<_MoveLocationFocusIntent>(
              onInvoke: (intent) {
                _moveFocus(intent.delta);
                return null;
              },
            ),
            _LocationFocusBoundaryIntent:
                CallbackAction<_LocationFocusBoundaryIntent>(
              onInvoke: (intent) {
                _focusBoundary(intent.last);
                return null;
              },
            ),
            _SelectFocusedLocationIntent:
                CallbackAction<_SelectFocusedLocationIntent>(
              onInvoke: (_) {
                _selectFocused();
                return null;
              },
            ),
            _DismissLocationIntent: CallbackAction<_DismissLocationIntent>(
              onInvoke: (_) {
                Navigator.maybePop(context);
                return null;
              },
            ),
          },
          child: FocusTraversalGroup(
            child: ListView.builder(
              key: const ValueKey('location-options'),
              controller: _scrollController,
              itemExtent: _optionExtent,
              padding: const EdgeInsets.only(bottom: 4, top: 2),
              itemCount: widget.options.length + (widget.hasMore ? 1 : 0),
              findChildIndexCallback: (key) {
                if (key is! ValueKey<String>) return null;
                final index = widget.options
                    .indexWhere((option) => option.code == key.value);
                return index < 0 ? null : index;
              },
              itemBuilder: (context, index) {
                if (index == widget.options.length) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      onPressed: widget.loadingMore ? null : widget.onLoadMore,
                      icon: widget.loadingMore
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.expand_more),
                      label: Text(widget.translate('Load more')),
                    ),
                  );
                }
                final option = widget.options[index];
                return _LocationOptionTile(
                  key: ValueKey(option.code),
                  option: option,
                  selected: option.code == widget.selectedCode,
                  focusNode: _nodeFor(option),
                  onSelected: () => widget.onSelected(option),
                  translate: widget.translate,
                );
              },
            ),
          ),
        ),
      );
}

class _LocationOptionTile extends StatelessWidget {
  const _LocationOptionTile({
    super.key,
    required this.option,
    required this.selected,
    required this.focusNode,
    required this.onSelected,
    required this.translate,
  });

  final _LocationOption option;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onSelected;
  final String Function(String) translate;

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: focusNode,
        child: Builder(
          builder: (context) {
            final focused = Focus.of(context).hasFocus;
            return Semantics(
              container: true,
              button: true,
              selected: selected,
              label: option.name,
              hint: translate(
                selected ? 'Selected location' : 'Activate to select',
              ),
              child: ExcludeSemantics(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onSelected,
                    canRequestFocus: false,
                    borderRadius: BorderRadius.circular(12),
                    hoverColor: AppColors.teal.withValues(alpha: 0.05),
                    child: AnimatedContainer(
                      key: ValueKey('location-option-${option.code}'),
                      duration: const Duration(milliseconds: 120),
                      constraints: const BoxConstraints(minHeight: 54),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFFEAF4F3)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: focused
                              ? AppColors.teal
                              : selected
                                  ? AppColors.teal.withValues(alpha: 0.55)
                                  : AppColors.border,
                          width: focused ? 2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              option.name,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            const Icon(
                              Icons.check_circle,
                              size: 20,
                              color: AppColors.tealDark,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

class _LocationSkeletonRows extends StatelessWidget {
  const _LocationSkeletonRows({required this.translate});

  final String Function(String) translate;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: translate('Loading locations'),
        child: ExcludeSemantics(
          child: ListView(
            padding: const EdgeInsets.only(top: 2),
            children: [
              for (var index = 0; index < 3; index++)
                Container(
                  height: 54,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _LocationEmptyState extends StatelessWidget {
  const _LocationEmptyState({
    required this.translate,
    required this.onClear,
  });

  final String Function(String) translate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_searching,
                size: 30,
                color: AppColors.muted,
              ),
              const SizedBox(height: 8),
              Text(
                translate('No locations found'),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                translate(
                    'Change the search or clear it to see other results.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.close),
                label: Text(translate('Clear search')),
              ),
            ],
          ),
        ),
      );
}

class _VillageSearchDialog extends StatefulWidget {
  const _VillageSearchDialog({
    required this.api,
    required this.subdistrictCode,
    required this.stateCode,
    required this.districtCode,
    required this.contextPath,
    required this.translate,
    required this.onRequestSubmitted,
    this.selectedCode,
  });

  final ApiClient api;
  final String subdistrictCode;
  final String stateCode;
  final String districtCode;
  final List<String> contextPath;
  final String Function(String) translate;
  final VoidCallback onRequestSubmitted;
  final String? selectedCode;

  @override
  State<_VillageSearchDialog> createState() => _VillageSearchDialogState();
}

class _VillageSearchDialogState extends State<_VillageSearchDialog> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _pinCode = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode(debugLabel: 'Search villages');
  final GlobalKey<_LocationOptionListState> _optionsKey =
      GlobalKey<_LocationOptionListState>();
  Timer? _debounce;
  List<_LocationOption> _villages = [];
  bool _loading = false;
  bool _hasNext = false;
  int _page = 0;
  int _requestId = 0;
  String? _error;
  String? _requestError;
  bool _searchPending = false;
  bool _submittingRequest = false;

  String _t(String text) => widget.translate(text);

  @override
  void initState() {
    super.initState();
    _searchFocusNode.onKeyEvent = _handleSearchKey;
  }

  KeyEventResult _handleSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_villages.isEmpty) return KeyEventResult.ignored;
      _optionsKey.currentState?.focusFirst();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.maybePop(context);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _searchChanged(String value) {
    _requestId++;
    _debounce?.cancel();
    setState(() {
      _villages = [];
      _page = 0;
      _hasNext = false;
      _error = null;
      _requestError = null;
      _loading = false;
      _searchPending = value.trim().length >= 2;
    });
    if (!_searchPending) return;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _loadPage(reset: true);
    });
  }

  void _clearSearch() {
    _search.clear();
    _pinCode.clear();
    _searchChanged('');
    _searchFocusNode.requestFocus();
  }

  Future<void> _loadPage({required bool reset}) async {
    final query = _search.text.trim();
    if (query.length < 2 || (_loading && !reset)) return;
    final requestId = ++_requestId;
    final requestedPage = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      _searchPending = false;
      _error = null;
      _requestError = null;
    });
    try {
      final results = await widget.api.getList(
        '/locations/villages',
        query: {
          'subdistrict_code': widget.subdistrictCode,
          'search': query,
          'page': requestedPage.toString(),
          'page_size': '20',
        },
      );
      if (!mounted || requestId != _requestId) return;
      final villages = results
          .whereType<Map>()
          .map(
            (item) => _LocationOption(
              code: item['lgd_code'].toString(),
              name: item['name'].toString(),
            ),
          )
          .toList();
      setState(() {
        _villages = reset ? villages : [..._villages, ...villages];
        _page = requestedPage;
        _hasNext = villages.length == 20;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'failed';
      });
    }
  }

  Future<void> _submitMissingLocation() async {
    if (_submittingRequest) return;
    final name = _search.text.trim();
    final pinCode = _pinCode.text.trim();
    if (name.length < 2 ||
        (pinCode.isNotEmpty && !RegExp(r'^\d{6}$').hasMatch(pinCode))) {
      setState(() {
        _requestError =
            _t('Enter a village name and a valid optional six-digit PIN');
      });
      return;
    }
    setState(() {
      _submittingRequest = true;
      _requestError = null;
    });
    try {
      await widget.api.post(
        '/locations/missing-requests',
        body: {
          'village_name': name,
          'state_code': widget.stateCode,
          'district_code': widget.districtCode,
          'subdistrict_code': widget.subdistrictCode,
          if (pinCode.isNotEmpty) 'pin_code': pinCode,
        },
      );
      if (!mounted) return;
      Navigator.pop(context);
      widget.onRequestSubmitted();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submittingRequest = false;
        _requestError = 'failed';
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _pinCode.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Widget _buildBody() {
    final hasQuery = _search.text.trim().length >= 2;
    if ((_loading || _searchPending) && _villages.isEmpty) {
      return _LocationSkeletonRows(translate: _t);
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _t('Unable to load locations. Please retry.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.danger),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loading ? null : () => _loadPage(reset: true),
              icon: const Icon(Icons.refresh),
              label: Text(_t('Retry')),
            ),
          ],
        ),
      );
    }
    if (!hasQuery) {
      return Center(
        child: Text(
          _t('Enter at least 2 characters to search'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
      );
    }
    if (_villages.isEmpty && !_loading) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          _LocationEmptyState(
            translate: _t,
            onClear: _clearSearch,
          ),
          if (_requestError != null) ...[
            const SizedBox(height: 8),
            Text(
              _requestError == 'failed'
                  ? _t('Unable to submit the missing village request.')
                  : _requestError!,
              style: const TextStyle(color: AppColors.danger),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            controller: _pinCode,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: InputDecoration(
              labelText: _t('PIN code (optional)'),
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: _submittingRequest ? null : _submitMissingLocation,
            child: Text(
              _submittingRequest
                  ? _t('Submitting request')
                  : _t('Request missing village'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(
              context,
              _LocationOption(code: '', name: _search.text.trim()),
            ),
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: Text('${_t('Use')} "${_search.text.trim()}"'),
          ),
        ],
      );
    }
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _LocationOptionList(
            key: _optionsKey,
            options: _villages,
            selectedCode: widget.selectedCode,
            searchFocusNode: _searchFocusNode,
            translate: _t,
            hasMore: _hasNext,
            loadingMore: _loading,
            onLoadMore: () => _loadPage(reset: false),
            onSelected: (village) => Navigator.pop(context, village),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _LocationDialogFrame(
      title: _t('Search village'),
      contextPath: widget.contextPath,
      translate: _t,
      child: Column(
        children: [
          _LocationSearchField(
            controller: _search,
            focusNode: _searchFocusNode,
            label: 'Village name',
            translate: _t,
            onChanged: _searchChanged,
          ),
          const SizedBox(height: 12),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}

class _LocationPickerDialog extends StatefulWidget {
  const _LocationPickerDialog({
    required this.title,
    required this.options,
    required this.selectedCode,
    required this.contextPath,
    required this.translate,
    this.allowCustomEntry = false,
  });

  final String title;
  final List<_LocationOption> options;
  final String? selectedCode;
  final List<String> contextPath;
  final String Function(String) translate;
  final bool allowCustomEntry;

  @override
  State<_LocationPickerDialog> createState() => _LocationPickerDialogState();
}

class _LocationPickerDialogState extends State<_LocationPickerDialog> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode(debugLabel: 'Search locations');
  final GlobalKey<_LocationOptionListState> _optionsKey =
      GlobalKey<_LocationOptionListState>();

  String _t(String text) => widget.translate(text);

  List<_LocationOption> get _filteredOptions {
    final query = _search.text.trim().toLowerCase();
    return widget.options
        .where((option) => option.name.toLowerCase().contains(query))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _searchFocusNode.onKeyEvent = _handleSearchKey;
  }

  KeyEventResult _handleSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_filteredOptions.isEmpty) return KeyEventResult.ignored;
      _optionsKey.currentState?.focusFirst();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.maybePop(context);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _searchChanged(String _) {
    setState(() {});
    final focusedCode = _optionsKey.currentState?._focusedCode;
    if (focusedCode != null &&
        !_filteredOptions.any((option) => option.code == focusedCode)) {
      _searchFocusNode.requestFocus();
    }
  }

  void _clearSearch() {
    _search.clear();
    setState(() {});
    _searchFocusNode.requestFocus();
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Widget _buildBody() {
    final options = _filteredOptions;
    if (options.isEmpty) {
      return _LocationEmptyState(
        translate: _t,
        onClear: _clearSearch,
      );
    }
    return _LocationOptionList(
      key: _optionsKey,
      options: options,
      selectedCode: widget.selectedCode,
      searchFocusNode: _searchFocusNode,
      translate: _t,
      onSelected: (option) => Navigator.pop(context, option),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customName = _search.text.trim();
    return _LocationDialogFrame(
      title: widget.title,
      contextPath: widget.contextPath,
      translate: _t,
      child: Column(
        children: [
          _LocationSearchField(
            controller: _search,
            focusNode: _searchFocusNode,
            label: 'Search',
            translate: _t,
            onChanged: _searchChanged,
          ),
          if (widget.allowCustomEntry && customName.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(
                  context,
                  _LocationOption(code: '', name: customName),
                ),
                icon: const Icon(Icons.edit_location_alt_outlined),
                label: Text('${_t('Use')} "$customName"'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }
}

class _LocationOption {
  const _LocationOption({required this.code, required this.name});

  final String code;
  final String name;
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
