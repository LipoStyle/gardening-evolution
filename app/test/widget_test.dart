import 'package:flutter_test/flutter_test.dart';
import 'package:gardening_app/models/client.dart';
import 'package:gardening_app/models/garden.dart';
import 'package:gardening_app/models/inventory.dart';
import 'package:gardening_app/services/payments.dart';
import 'package:gardening_app/services/urgency.dart';

void main() {
  group('Λήξη φαρμάκου', () {
    Remedy expiringIn(int days) {
      final now = DateTime.now();
      return Remedy(name: 'x', expiryDate: DateTime(now.year, now.month, now.day + days));
    }

    test('ισχύει ακόμα τη μέρα που λήγει', () {
      expect(expiringIn(0).isExpired, isFalse);
      expect(expiringIn(0).expiresSoon, isTrue);
    });
    test('χθες = έληξε', () {
      expect(expiringIn(-1).isExpired, isTrue);
      expect(expiringIn(-1).expiresSoon, isFalse);
    });
    test('όριο 90 ημερών', () {
      expect(expiringIn(90).expiresSoon, isTrue);
      expect(expiringIn(91).expiresSoon, isFalse);
    });
    test('χωρίς ημερομηνία', () {
      expect(Remedy(name: 'x').isExpired, isFalse);
      expect(Remedy(name: 'x').expiresSoon, isFalse);
    });
  });

  group('Μήνες πληρωμών', () {
    Map<String, dynamic> row(String month, {bool paid = true}) =>
        {'id': month, 'month': month, 'paid': paid, 'created_at': '2026-11-05T10:00:00Z'};
    List<String> months(List<Map<String, dynamic>> rows, {DateTime? since, DateTime? today}) => [
          for (final m in buildPaymentMonths(rows, clientSince: since, today: today ?? DateTime(2027, 1, 1)))
            '${m.month.month}/${m.month.year}${m.paid ? ' ok' : ''}',
        ];

    test('ο Δεκέμβριος δεν χάνεται όταν μπει ο Ιανουάριος', () {
      expect(months([row('November 2026')]), ['1/2027', '12/2026', '11/2026 ok']);
    });
    test('χωρίς καμία εγγραφή φαίνονται όλοι από τον Νοέμβριο 2026', () {
      expect(months([]), ['1/2027', '12/2026', '11/2026']);
      expect(months([], since: DateTime(2025, 3, 2)), ['1/2027', '12/2026', '11/2026']);
      expect(months([], today: DateTime(2027, 3, 31)).length, 5);
    });
    test('νέος πελάτης ξεκινά από τον μήνα που μπήκε', () {
      expect(months([], since: DateTime(2026, 12, 20)), ['1/2027', '12/2026']);
      expect(months([row('November 2026')], since: DateTime(2027, 1, 1)), ['1/2027', '12/2026', '11/2026 ok']);
    });
    test('η έναρξη συνεργασίας υπερισχύει της καταχώρησης', () {
      final m = {'id': 'c', 'created_at': '2026-12-10T10:00:00Z'};
      expect(Client.fromMap(m).billingSince!.month, 12);
      expect(Client.fromMap({...m, 'start_date': '2027-01-04'}).billingSince, DateTime(2027, 1, 4));
    });
    test('παλιότερες εγγραφές μένουν, χωρίς να γεμίζουν κενά πριν τον Νοέμβριο', () {
      expect(months([row('August 2026', paid: false)]), ['1/2027', '12/2026', '11/2026', '8/2026']);
    });
  });

  group('Χρώμα επείγοντος πελάτη', () {
    Urgency at(DateTime today, List<DateTime> postponed, [List<DateTime> visits = const []]) =>
        urgencyOf(postponed: postponed, visits: visits, today: today);
    final jan4 = DateTime(2027, 1, 4, 9);

    test('χωρίς αναβολή είναι πράσινο', () {
      expect(at(DateTime(2027, 1, 20), []), Urgency.ok);
    });
    test('πορτοκαλί ως την 4η μέρα, κόκκινο από την 5η', () {
      expect(at(DateTime(2027, 1, 2), [jan4]), Urgency.postponed);
      expect(at(DateTime(2027, 1, 8, 23), [jan4]), Urgency.postponed);
      expect(at(DateTime(2027, 1, 9, 0), [jan4]), Urgency.urgent);
    });
    test('δεύτερη αναβολή δεν μηδενίζει το μέτρημα', () {
      expect(at(DateTime(2027, 1, 9), [DateTime(2027, 1, 8), jan4]), Urgency.urgent);
    });
    test('η επίσκεψη το ξανακάνει πράσινο, μια παλιότερη όχι', () {
      expect(at(DateTime(2027, 1, 9), [jan4], [DateTime(2027, 1, 7)]), Urgency.ok);
      expect(at(DateTime(2027, 1, 9), [jan4], [DateTime(2027, 1, 4)]), Urgency.ok);
      expect(at(DateTime(2027, 1, 9), [jan4], [DateTime(2026, 12, 30)]), Urgency.urgent);
    });
    test('νέα αναβολή μετά από επίσκεψη μετράει από την αρχή', () {
      expect(at(DateTime(2027, 1, 14), [jan4, DateTime(2027, 1, 12)], [DateTime(2027, 1, 7)]), Urgency.postponed);
    });
    test('η αλλαγή ώρας δεν χάνει μέρα', () {
      expect(at(DateTime(2027, 3, 31), [DateTime(2027, 3, 26)]), Urgency.urgent);
    });
  });

  test('Τα φυτά μένουν μέσα όταν μικραίνει ο χάρτης', () {
    expect(MapPlant(id: '1', x: 18, y: 2, w: 3, h: 3).fittedTo(10, 10), (7, 2, 3, 3));
    expect(MapPlant(id: '2', x: 0, y: 0, w: 5, h: 1).fittedTo(3, 3), (0, 0, 3, 1));
    expect(MapPlant(id: '3', x: 1, y: 1).fittedTo(10, 10), (1, 1, 1, 1));
  });
}
