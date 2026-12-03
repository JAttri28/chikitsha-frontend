import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swasthya_setu/core/api_client.dart';
import 'package:swasthya_setu/features/location/location_selector.dart';

class _LocationClient extends http.BaseClient {
  _LocationClient({this.stateCount = 2});

  final int stateCount;
  bool failDistrictsOnce = false;
  bool failVillagesOnce = false;
  Completer<http.StreamedResponse>? heldStatesResponse;
  final List<Uri> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request.url);
    final path = request.url.path;
    if (path.endsWith('/locations/states') && heldStatesResponse != null) {
      return heldStatesResponse!.future;
    }
    late final Object response;
    var status = 200;
    if (path.endsWith('/locations/states')) {
      response = List.generate(
        stateCount,
        (index) => {
          'lgd_code': 'S${index + 1}',
          'name': index == 0
              ? 'Alpha State'
              : index == 1
                  ? 'Beta State'
                  : 'State ${index + 1}',
        },
      );
    } else if (path.endsWith('/locations/districts')) {
      if (failDistrictsOnce) {
        failDistrictsOnce = false;
        status = 503;
        response = {'detail': 'Directory unavailable'};
      } else {
        response = [
          {
            'lgd_code':
                request.url.queryParameters['state_code'] == 'S1' ? 'D1' : 'D2',
            'name': 'Central District',
          }
        ];
      }
    } else if (path.endsWith('/locations/subdistricts')) {
      response = [
        {
          'lgd_code': request.url.queryParameters['district_code'] == 'D1'
              ? 'SD1'
              : 'SD2',
          'name': 'North Sub-district',
        }
      ];
    } else if (path.endsWith('/locations/villages')) {
      final query = request.url.queryParameters['search'] ?? '';
      final page = request.url.queryParameters['page'] ?? '1';
      if (failVillagesOnce) {
        failVillagesOnce = false;
        status = 503;
        response = {'detail': 'Directory unavailable'};
      } else if (query.toLowerCase().contains('paged')) {
        response = page == '1'
            ? List.generate(
                20,
                (index) => {
                  'lgd_code': 'P${index + 1}',
                  'name': 'Paged Village ${index + 1}',
                },
              )
            : page == '2'
                ? [
                    {'lgd_code': 'P21', 'name': 'Paged Village 21'},
                  ]
                : <Map<String, String>>[];
      } else {
        response = query.toLowerCase().contains('sam') && page == '1'
            ? [
                {
                  'lgd_code': 'V1',
                  'name': 'Sample Village',
                }
              ]
            : <Map<String, String>>[];
      }
    } else if (path.endsWith('/locations/missing-requests')) {
      response = {'id': 'request-1', 'status': 'PENDING'};
    } else {
      status = 404;
      response = {'detail': 'Unexpected route'};
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      status,
      headers: const {'content-type': 'application/json'},
    );
  }
}

void main() {
  Future<void> tapLocationField(WidgetTester tester, int index) async {
    await tester.tap(find.byType(InputDecorator).at(index));
    await tester.pumpAndSettle();
  }

  Future<void> selectFromSearch(
    WidgetTester tester,
    String query,
    String result,
  ) async {
    await tester.enterText(find.byType(TextField).last, query);
    await tester.pumpAndSettle();
    await tester.tap(find.text(result).last);
    await tester.pumpAndSettle();
  }

  testWidgets('cascades selections and searches villages by page',
      (tester) async {
    final httpClient = _LocationClient();
    LocationSelection? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (value) => selection = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    await tapLocationField(tester, 1);
    await selectFromSearch(tester, 'central', 'Central District');
    await tapLocationField(tester, 2);
    await selectFromSearch(tester, 'north', 'North Sub-district');
    await tapLocationField(tester, 3);
    await tester.enterText(find.byType(TextField).last, 'sample');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selection?.isComplete, isTrue);
    expect(selection?.villageCode, 'V1');
    expect(find.text('Alpha State'), findsOneWidget);
    expect(find.text('Central District'), findsOneWidget);
    expect(find.text('North Sub-district'), findsOneWidget);
    expect(find.text('Sample Village'), findsOneWidget);
    expect(find.textContaining('Selected location:'), findsNothing);
    expect(find.textContaining('Selected location:'), findsNothing);
    final villageRequest =
        httpClient.requests.lastWhere((uri) => uri.path.endsWith('/villages'));
    expect(villageRequest.queryParameters['page_size'], '20');
    expect(villageRequest.queryParameters['subdistrict_code'], 'SD1');

    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'beta', 'Beta State');
    expect(selection?.stateCode, 'S2');
    expect(selection?.districtCode, isNull);
    expect(selection?.subdistrictCode, isNull);
    expect(selection?.villageCode, isNull);
    expect(find.text('Central District'), findsNothing);
    expect(find.text('Beta State'), findsOneWidget);
    expect(find.textContaining('Selected location:'), findsNothing);
  });

  testWidgets('renders four location fields without breadcrumb chips',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(InputDecorator), findsNWidgets(4));
    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('State / Union Territory'), findsOneWidget);
    expect(find.text('District'), findsOneWidget);
    expect(find.text('Block / Tehsil / Sub-district'), findsOneWidget);
    expect(find.text('Village'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('location-breadcrumb-state')), findsNothing);
    expect(find.textContaining('Selected location:'), findsNothing);
  });

  testWidgets('existing profile codes remain selected on edit', (tester) async {
    final httpClient = _LocationClient();
    const initial = LocationSelection(
      stateCode: 'S1',
      stateName: 'Alpha State',
      districtCode: 'D1',
      districtName: 'Central District',
      subdistrictCode: 'SD1',
      subdistrictName: 'North Sub-district',
      villageCode: 'V1',
      villageName: 'Sample Village',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            initialValue: initial,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alpha State'), findsOneWidget);
    expect(find.text('Central District'), findsOneWidget);
    expect(find.text('North Sub-district'), findsOneWidget);
    expect(find.text('Sample Village'), findsOneWidget);
  });

  testWidgets('location labels are available in Hindi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            languageCode: 'hi',
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('राज्य / केंद्र शासित प्रदेश'), findsOneWidget);
    expect(find.text('ज़िला'), findsOneWidget);
    expect(find.text('ब्लॉक / तहसील / उप-ज़िला'), findsOneWidget);
    expect(find.text('गाँव'), findsOneWidget);
  });

  testWidgets('location codes stay hidden and option rows show focus',
      (tester) async {
    const initial = LocationSelection(
      stateCode: 'S1',
      stateName: 'Alpha State',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            initialValue: initial,
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);

    expect(find.text('Alpha State'), findsNWidgets(2));
    expect(find.text('S1'), findsNothing);
    final row = find.byKey(const ValueKey('location-option-S1'));
    expect(row, findsOneWidget);
    final container = tester.widget<AnimatedContainer>(row);
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.border, isA<Border>());

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final focused = tester.widget<AnimatedContainer>(row);
    final focusedDecoration = focused.decoration! as BoxDecoration;
    expect((focusedDecoration.border! as Border).top.width, 2);
  });

  testWidgets('keyboard search navigation selects and Escape closes',
      (tester) async {
    final httpClient = _LocationClient();
    LocationSelection? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (value) => selection = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);

    await tester.enterText(
      find.byKey(const ValueKey('location-search')),
      'state',
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(find.byType(TextField), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(selection?.stateCode, 'S2');

    await tapLocationField(tester, 0);
    await tester.enterText(
        find.byKey(const ValueKey('location-search')), 'beta');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(selection?.stateCode, 'S2');
  });

  testWidgets('arrow navigation scrolls only the list and selects one step',
      (tester) async {
    final httpClient = _LocationClient(stateCount: 20);
    LocationSelection? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (value) => selection = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);

    final dialog = find.byType(Dialog);
    final initialDialogRect = tester.getRect(dialog);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option Alpha State',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option Beta State',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option Alpha State',
    );

    for (var index = 0; index < 10; index++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }

    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option State 11',
    );
    expect(tester.getRect(dialog), initialDialogRect);
    final listRect = tester.getRect(
      find.byKey(const ValueKey('location-options')),
    );
    final focusedOptionRect = tester.getRect(
      find.byKey(const ValueKey('location-option-S11')),
    );
    expect(focusedOptionRect.top, greaterThanOrEqualTo(listRect.top));
    expect(focusedOptionRect.bottom, lessThanOrEqualTo(listRect.bottom));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option State 10',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selection?.stateCode, 'S10');
    expect(find.byType(Dialog), findsNothing);

    await tapLocationField(tester, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(selection?.stateCode, 'S10');
  });

  testWidgets('focused selector fields open from the keyboard', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final focusFinder = find.ancestor(
      of: find.byType(InputDecorator).first,
      matching: find.byType(Focus),
    );
    final fieldFocus = tester
        .widgetList<Focus>(focusFinder)
        .firstWhere((focus) => focus.focusNode?.debugLabel == 'Select state');
    final focusNode = fieldFocus.focusNode!;
    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('Tab moves focus to the next enabled location control',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');

    FocusNode fieldFocus(int index, String label) => tester
        .widgetList<Focus>(
          find.ancestor(
            of: find.byType(InputDecorator).at(index),
            matching: find.byType(Focus),
          ),
        )
        .firstWhere((focus) => focus.focusNode?.debugLabel == label)
        .focusNode!;

    final stateFocus = fieldFocus(0, 'Select state');
    final districtFocus = fieldFocus(1, 'Select district');
    stateFocus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    expect(FocusManager.instance.primaryFocus, same(districtFocus));
  });

  testWidgets('empty search can be cleared on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await tester.enterText(
      find.byKey(const ValueKey('location-search')),
      'missing',
    );
    await tester.pumpAndSettle();

    expect(find.text('No locations found'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('No locations found'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('village search remains usable with a mobile keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: _LocationClient()),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    await tapLocationField(tester, 1);
    await selectFromSearch(tester, 'central', 'Central District');
    await tapLocationField(tester, 2);
    await selectFromSearch(tester, 'north', 'North Sub-district');
    await tapLocationField(tester, 3);

    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('location-search')),
      'missing village',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No locations found'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Request missing village'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Request missing village'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a loading indicator while states are fetched',
      (tester) async {
    final httpClient = _LocationClient()
      ..heldStatesResponse = Completer<http.StreamedResponse>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    httpClient.heldStatesResponse!.complete(
      http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode([
              {'lgd_code': 'S1', 'name': 'Alpha State'},
            ]),
          ),
        ),
        200,
        headers: const {'content-type': 'application/json'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha State'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('location API failures offer retry', (tester) async {
    final httpClient = _LocationClient()..failDistrictsOnce = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    expect(
      find.text('Unable to load locations. Please retry.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to load locations. Please retry.'),
      findsNothing,
    );
    expect(find.byType(InputDecorator).at(1), findsOneWidget);
  });

  testWidgets('village search errors are safe and retryable', (tester) async {
    final httpClient = _LocationClient()..failVillagesOnce = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    await tapLocationField(tester, 1);
    await selectFromSearch(tester, 'central', 'Central District');
    await tapLocationField(tester, 2);
    await selectFromSearch(tester, 'north', 'North Sub-district');
    await tapLocationField(tester, 3);
    await tester.enterText(
      find.byKey(const ValueKey('location-search')),
      'sample',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(
      find.text('Unable to load locations. Please retry.'),
      findsOneWidget,
    );
    expect(find.textContaining('Directory unavailable'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Sample Village'), findsOneWidget);
  });

  testWidgets('village pagination continues with the next server page',
      (tester) async {
    final httpClient = _LocationClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    await tapLocationField(tester, 1);
    await selectFromSearch(tester, 'central', 'Central District');
    await tapLocationField(tester, 2);
    await selectFromSearch(tester, 'north', 'North Sub-district');
    await tapLocationField(tester, 3);
    await tester.enterText(
      find.byKey(const ValueKey('location-search')),
      'paged',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option Paged Village 20',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Paged Village 21'), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'Location option Paged Village 21',
    );
    expect(
      httpClient.requests
          .lastWhere((uri) => uri.path.endsWith('/villages'))
          .queryParameters['page'],
      '2',
    );
  });

  testWidgets('missing village can be submitted without GPS', (tester) async {
    final httpClient = _LocationClient();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: ApiClient(httpClient: httpClient),
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapLocationField(tester, 0);
    await selectFromSearch(tester, 'alpha', 'Alpha State');
    await tapLocationField(tester, 1);
    await selectFromSearch(tester, 'central', 'Central District');
    await tapLocationField(tester, 2);
    await selectFromSearch(tester, 'north', 'North Sub-district');
    await tapLocationField(tester, 3);
    await tester.enterText(find.byType(TextField).first, 'missing village');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request missing village'));
    await tester.pumpAndSettle();

    expect(
      httpClient.requests.any(
        (uri) => uri.path.endsWith('/locations/missing-requests'),
      ),
      isTrue,
    );
    expect(find.text('Missing village request submitted'), findsOneWidget);
  });

  testWidgets('allows typing custom state, district and village names',
      (tester) async {
    LocationSelection? latest;
    final api = ApiClient(httpClient: _LocationClient());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocationSelector(
            apiClient: api,
            onChanged: (value) => latest = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Custom state
    await tester.tap(find.text('State / Union Territory'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'My Custom State');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use "My Custom State"'));
    await tester.pumpAndSettle();

    // Custom district
    await tester.tap(find.text('District'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'My Custom District');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use "My Custom District"'));
    await tester.pumpAndSettle();

    // Custom village
    await tester.tap(find.text('Village'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'My Custom Village');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use "My Custom Village"'));
    await tester.pumpAndSettle();

    expect(latest, isNotNull);
    expect(latest!.isUsable, isTrue);
    expect(latest!.isComplete, isFalse);
    expect(latest!.toApiFields(), {
      'state': 'My Custom State',
      'district': 'My Custom District',
      'village': 'My Custom Village',
    });
  });
}
