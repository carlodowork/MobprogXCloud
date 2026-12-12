import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:queuedrop/main.dart';
import 'package:queuedrop/models/active_ticket_snapshot.dart';
import 'package:queuedrop/models/branch.dart';
import 'package:queuedrop/models/guest_session.dart';
import 'package:queuedrop/models/owner_setup_draft.dart';
import 'package:queuedrop/models/queue_room.dart';
import 'package:queuedrop/models/queue_ticket.dart';
import 'package:queuedrop/screens/room_select_screen.dart';
import 'package:queuedrop/service/queuedrop_api_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(json.encode(body), status, headers: {'content-type': 'application/json'});

ActiveTicketSnapshot _snapshot() => const ActiveTicketSnapshot(
      roomId: 'room-1',
      roomName: 'Records',
      ticketId: 'ticket-1',
      ticketNo: 7,
      status: 'waiting',
    );

void main() {
  group('home screen', () {
    testWidgets('shows the three entry points and no View My Queue', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const QueueDropApp());
      await tester.pump();

      expect(find.text('Register as an Owner'), findsOneWidget);
      expect(find.text('Login as Owner'), findsOneWidget);
      expect(find.text('Scan QR Code'), findsOneWidget);
      expect(find.text('View My Queue'), findsNothing);
    });

    testWidgets('shows View My Queue for a stored active ticket', (tester) async {
      SharedPreferences.setMockInitialValues({
        'qd_active_ticket_snapshot': _snapshot().encode(),
        'qd_device_id': 'device-1',
        'qd_guest_token': 'guest-token',
        'qd_expires_at': DateTime.now().add(const Duration(hours: 2)).toIso8601String(),
      });
      final api = QueueDropApiService(
        client: MockClient((request) async {
          return _json({'ticketId': 'ticket-1', 'ticketNo': 7, 'status': 'called'});
        }),
      );

      await tester.pumpWidget(QueueDropApp(apiService: api));
      await tester.pumpAndSettle();

      expect(find.text('View My Queue'), findsOneWidget);
    });

    testWidgets('hides View My Queue when the ticket is terminal', (tester) async {
      SharedPreferences.setMockInitialValues({
        'qd_active_ticket_snapshot': _snapshot().encode(),
        'qd_device_id': 'device-1',
        'qd_guest_token': 'guest-token',
        'qd_expires_at': DateTime.now().add(const Duration(hours: 2)).toIso8601String(),
      });
      final api = QueueDropApiService(
        client: MockClient((request) async {
          return _json({'ticketId': 'ticket-1', 'ticketNo': 7, 'status': 'no_show'});
        }),
      );

      await tester.pumpWidget(QueueDropApp(apiService: api));
      await tester.pumpAndSettle();

      expect(find.text('View My Queue'), findsNothing);
    });
  });

  group('QueueTicket', () {
    test('terminal statuses are cancelled, completed and no_show', () {
      for (final status in ['cancelled', 'completed', 'no_show']) {
        expect(QueueTicket.fromJson({'ticketId': 't', 'status': status}).isTerminal, isTrue);
      }
      for (final status in ['waiting', 'called', 'serving', 'something_new']) {
        expect(QueueTicket.fromJson({'ticketId': 't', 'status': status}).isTerminal, isFalse);
      }
    });

    test('reads a nested ticket and tolerates missing fields', () {
      final ticket = QueueTicket.fromJson({
        'ticket': {'ticketId': 'abc', 'ticketNo': '12'},
      });
      expect(ticket.ticketId, 'abc');
      expect(ticket.ticketNo, 12);
      expect(ticket.status, 'unknown');
    });
  });

  group('GuestSession', () {
    test('detects expiry', () {
      final past = DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String();
      final future = DateTime.now().add(const Duration(hours: 1)).toIso8601String();
      expect(GuestSession.isExpiredAt(past), isTrue);
      expect(GuestSession.isExpiredAt(future), isFalse);
      expect(GuestSession.isExpiredAt(null), isFalse);
    });
  });

  group('QueueDropApiService', () {
    test('branch lookup is public, uses /dev once and returns all rooms', () async {
      late http.Request captured;
      final api = QueueDropApiService(
        client: MockClient((request) async {
          captured = request;
          return _json({
            'branch': {'branchId': 'b1', 'branchName': 'Main Branch', 'joinCode': '123456'},
            'rooms': [
              {'roomId': 'r1', 'roomName': 'Main'},
              {'roomId': 'r2', 'roomName': 'Massage'},
              {'roomId': 'r3', 'roomName': 'Old', 'status': 'closed'},
            ],
          });
        }),
      );

      final lookup = await api.resolveBranchByCode('123456');

      expect(captured.url.path, '/dev/v1/rooms/code/123456');
      expect(captured.headers.containsKey('Authorization'), isFalse);
      expect(captured.headers['Accept'], 'application/json');
      expect(lookup.branch.name, 'Main Branch');
      expect(lookup.branch.joinCode, '123456');
      expect(lookup.rooms.length, 3);
      expect(lookup.activeRooms.map((r) => r.roomName), ['Main', 'Massage']);
    });

    test('branch lookup falls back to the scanned code and a legacy single room', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async {
          return _json({'roomId': 'room-1', 'roomName': 'Records'});
        }),
      );

      final lookup = await api.resolveBranchByCode('123456');

      expect(lookup.branch.joinCode, '123456');
      expect(lookup.rooms.single.roomId, 'room-1');
    });

    test('rejects a join code that is not six digits', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({})),
      );
      expect(api.resolveBranchByCode('12ab56'), throwsA(isA<QueueDropApiException>()));
    });

    test('owner profile reads branch join code, rooms and services', () async {
      late http.Request captured;
      final api = QueueDropApiService(
        client: MockClient((request) async {
          captured = request;
          return _json({
            'business': {'businessId': 'biz', 'businessName': 'ABC Salon'},
            'branch': {'branchId': 'b1', 'name': 'Main Branch', 'joinCode': '037752'},
            'rooms': [
              {
                'roomId': 'r1',
                'name': 'Haircut',
                'roomName': 'Haircut',
                'status': 'active',
                'services': [
                  {'serviceId': 's1', 'name': 'Haircut', 'averageDurationMinutes': 30},
                ],
              },
              {'roomId': 'r2', 'roomName': 'Nails', 'status': 'active', 'services': []},
            ],
            'room': {},
            'services': [],
          });
        }),
      );

      final profile = await api.getOwnerProfile(accessToken: 'access-token');

      expect(captured.url.path, '/dev/v1/owner/me');
      expect(captured.headers['Authorization'], 'Bearer access-token');
      expect(profile.businessName, 'ABC Salon');
      expect(profile.branch!.joinCode, '037752');
      expect(profile.branch!.hasValidJoinCode, isTrue);
      expect(profile.rooms.map((r) => r.room.roomName), ['Haircut', 'Nails']);
      expect(profile.rooms.first.services.single.serviceId, 's1');
    });

    test('owner profile keeps leading zeros if the join code arrives as a number', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async {
          return _json({
            'branch': {'branchId': 'b1', 'name': 'Main', 'joinCode': 37752},
            'rooms': [],
          });
        }),
      );
      final profile = await api.getOwnerProfile(accessToken: 't');
      expect(profile.branch!.joinCode, '037752');
    });

    test('404 OWNER_BUSINESS_NOT_FOUND is recognised as a missing business', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({
              'error': 'OWNER_BUSINESS_NOT_FOUND',
              'message': 'No business registration was found for this account.',
            }, 404)),
      );
      await expectLater(
        api.getOwnerProfile(accessToken: 't'),
        throwsA(isA<QueueDropApiException>()
            .having((e) => e.isOwnerBusinessMissing, 'isOwnerBusinessMissing', isTrue)),
      );
    });

    test('a plain 404 is not treated as a missing business', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({'message': 'Not Found'}, 404)),
      );
      await expectLater(
        api.getOwnerProfile(accessToken: 't'),
        throwsA(isA<QueueDropApiException>()
            .having((e) => e.isOwnerBusinessMissing, 'isOwnerBusinessMissing', isFalse)),
      );
    });

    test('403 OWNER_ROLE_REQUIRED is separate from a missing business', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({
              'error': 'OWNER_ROLE_REQUIRED',
              'message': 'Business owner access is required.',
            }, 403)),
      );
      await expectLater(
        api.getOwnerProfile(accessToken: 't'),
        throwsA(isA<QueueDropApiException>()
            .having((e) => e.isOwnerRoleRequired, 'isOwnerRoleRequired', isTrue)
            .having((e) => e.isOwnerBusinessMissing, 'isOwnerBusinessMissing', isFalse)),
      );
    });

    test('onboarding sends the documented body and reads the response', () async {
      late http.Request captured;
      final api = QueueDropApiService(
        client: MockClient((request) async {
          captured = request;
          return _json({
            'business': {'branchName': 'Main Branch', 'joinCode': '401390'},
            'branch': {'branchId': 'b1', 'name': 'Main Branch'},
            'joinCode': '401390',
            'requiresTokenRefresh': true,
          }, 201);
        }),
      );
      final draft = OwnerSetupDraft()
        ..businessName = 'ABC Salon'
        ..businessType = 'Salon / Beauty'
        ..businessAddress = '1 Demo St'
        ..contactNumber = '0917'
        ..branchName = 'Main Branch';
      draft.rooms
        ..clear()
        ..add(RoomDraft(name: 'Haircut', minutes: 30));

      final result = await api.submitOwnerOnboarding(
        accessToken: 'tok',
        payload: draft.toPayload(),
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, '/dev/v1/owner/onboarding');
      expect(captured.headers['Authorization'], 'Bearer tok');
      final body = json.decode(captured.body) as Map<String, dynamic>;
      expect(body['businessName'], 'ABC Salon');
      expect(body['branchName'], 'Main Branch');
      final room = (body['rooms'] as List).single as Map<String, dynamic>;
      expect(room['roomName'], 'Haircut');
      expect((room['services'] as List).single,
          {'name': 'Haircut', 'averageDurationMinutes': 30});
      expect(result.joinCode, '401390');
      expect(result.requiresTokenRefresh, isTrue);
    });

    test('onboarding validation errors surface the server message', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({
              'error': 'INVALID_REQUEST',
              'message': 'businessName is required.',
            }, 400)),
      );
      await expectLater(
        api.submitOwnerOnboarding(accessToken: 't', payload: const {}),
        throwsA(isA<QueueDropApiException>()
            .having((e) => e.message, 'message', 'businessName is required.')),
      );
    });

    test('call next sends no body when no counter label is set', () async {
      late http.Request captured;
      final api = QueueDropApiService(
        client: MockClient((request) async {
          captured = request;
          return _json({});
        }),
      );

      await api.callNext(roomId: 'room-1', accessToken: 't');

      expect(captured.method, 'POST');
      expect(captured.body, isEmpty);
      expect(captured.headers.containsKey('Content-Type'), isFalse);
    });

    test('maps a 409 to an exception carrying the status code', () async {
      final api = QueueDropApiService(
        client: MockClient((request) async => _json({'message': 'ACTIVE_TICKET_EXISTS'}, 409)),
      );

      expect(
        api.joinQueue(roomId: 'r', guestToken: 't', nickname: 'Ana', serviceId: 's'),
        throwsA(isA<QueueDropApiException>().having((e) => e.statusCode, 'statusCode', 409)),
      );
    });
  });

  group('room selection', () {
    testWidgets('lists the branch rooms and loads services for the chosen room', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final paths = <String>[];
      final api = QueueDropApiService(
        client: MockClient((request) async {
          paths.add(request.url.path);
          return _json({
            'services': [
              {'serviceId': 's1', 'name': 'Swedish massage', 'averageDurationMinutes': 30},
            ],
          });
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RoomSelectScreen(
            branch: const Branch(branchId: 'b1', name: 'Main Branch', joinCode: '123456'),
            rooms: const [
              QueueRoom(roomId: 'r1', roomName: 'Main'),
              QueueRoom(roomId: 'r2', roomName: 'Massage'),
            ],
            apiService: api,
          ),
        ),
      );

      expect(find.text('Main Branch'), findsOneWidget);
      expect(find.text('Main'), findsOneWidget);
      expect(find.text('Massage'), findsOneWidget);

      await tester.tap(find.text('Massage'));
      await tester.pumpAndSettle();

      expect(paths, ['/dev/v1/rooms/r2/services']);
      expect(find.text('Swedish massage'), findsOneWidget);
    });
  });
}
