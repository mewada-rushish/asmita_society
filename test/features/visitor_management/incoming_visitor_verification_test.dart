import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asmita_society/core/services/incoming_visitor_service.dart';
import 'package:asmita_society/features/visitor_management/data/repositories/industrial_visit_repository.dart';
import 'package:asmita_society/features/visitor_management/presentation/screens/incoming_visitor_screen.dart';

class _Mock409Adapter implements HttpClientAdapter {
  final Map<String, dynamic> responseData;
  _Mock409Adapter(this.responseData);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: options,
        statusCode: 409,
        data: responseData,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Visitor Management Verification', () {
    test('IncomingVisitorService persists handled visit IDs in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      await IncomingVisitorService.markVisitHandled(10);

      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList('handled_incoming_visit_ids');
      expect(stored, contains('10'));
    });

    test('IncomingVisitorData parses status from map', () {
      final data = IncomingVisitorData.fromMap({
        'visit_id': '10',
        'visitor_name': 'Arjun Nair',
        'status': 'PENDING',
      });
      expect(data.visitId, 10);
      expect(data.visitorName, 'Arjun Nair');
      expect(data.status, 'PENDING');
    });

    test('handleVisitAction treats already-handled 409 as already_handled=true', () async {
      final dio = Dio()
        ..httpClientAdapter = _Mock409Adapter({
          'message': 'Visit has already been approved.',
          'status': 'APPROVED',
        });
      final repo = IndustrialVisitRepository(dio: dio);

      final res = await repo.handleVisitAction(10, action: 'APPROVE');
      expect(res['already_handled'], isTrue);
      expect(res['status'], 'APPROVED');
    });

    test('handleVisitAction rethrows 409 when backend returns Cannot acknowledge PENDING', () async {
      final dio = Dio()
        ..httpClientAdapter = _Mock409Adapter({
          'message': "Cannot acknowledge visit with status 'PENDING'.",
        });
      final repo = IndustrialVisitRepository(dio: dio);

      expect(
        () => repo.handleVisitAction(10, action: 'ACKNOWLEDGE'),
        throwsA(isA<DioException>()),
      );
    });

    testWidgets('IncomingVisitorScreen hides Acknowledge on PENDING and shows Slide Approve/Decline', (tester) async {
      SharedPreferences.setMockInitialValues({});
      const data = IncomingVisitorData(
        visitId: 10,
        visitorName: 'Arjun Nair',
        status: 'PENDING',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: IncomingVisitorScreen(data: data),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Acknowledge'), findsNothing);
    });

    testWidgets('IncomingVisitorScreen shows Acknowledge when status is not PENDING', (tester) async {
      SharedPreferences.setMockInitialValues({});
      const data = IncomingVisitorData(
        visitId: 11,
        visitorName: 'Arjun Nair',
        status: 'APPROVED',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: IncomingVisitorScreen(data: data),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Acknowledge'), findsOneWidget);
    });
  });
}
