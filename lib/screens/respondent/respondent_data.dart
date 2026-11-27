// lib/screens/respondent/respondent_data.dart
// What the respondent area reads, as react-web's shared queries
// (lib/shared-queries.ts): the establishment, the open campaign, the
// filings (DSMO and ONEFOP, each allowed to fail on its own, like
// Promise.allSettled there) and the messages.

import 'package:dio/dio.dart' show Response;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api_client.dart';

class RespondentData {
  final Map<String, dynamic>? company;
  final Map<String, dynamic>? quarter;
  final List<Map<String, dynamic>> dsmo;
  final List<Map<String, dynamic>> onefop;
  final List<Map<String, dynamic>> notifications;
  final int unreadCount;

  const RespondentData({
    this.company,
    this.quarter,
    this.dsmo = const [],
    this.onefop = const [],
    this.notifications = const [],
    this.unreadCount = 0,
  });

  RespondentData withNotificationRead(String id) => RespondentData(
        company: company,
        quarter: quarter,
        dsmo: dsmo,
        onefop: onefop,
        notifications: [
          for (final n in notifications)
            n['id'] == id ? {...n, 'readAt': DateTime.now().toUtc().toIso8601String()} : n,
        ],
        unreadCount: unreadCount > 0 ? unreadCount - 1 : 0,
      );
}

List<Map<String, dynamic>> _maps(dynamic v) => v is List
    ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)]
    : const [];

Future<T?> _settled<T>(Future<T> f) async {
  try {
    return await f;
  } catch (_) {
    return null;
  }
}

final respondentDataProvider = FutureProvider.autoDispose<RespondentData>((ref) async {
  final api = ref.read(apiClientProvider);
  final results = await Future.wait([
    _settled(api.getMyCompany()),
    _settled(api.getActiveQuarter()),
    _settled(api.getDeclarations()),
    _settled(api.getMyOnefopSubmissions()),
    _settled(api.get('/auth/me/notifications', queryParameters: {'limit': 50})),
    _settled(api.get('/auth/me/notifications/unread-count')),
  ]);
  final notifications = (results[4] as Response?)?.data;
  final unreadData = (results[5] as Response?)?.data;
  return RespondentData(
    company: results[0] as Map<String, dynamic>?,
    quarter: results[1] as Map<String, dynamic>?,
    dsmo: _maps(results[2]),
    onefop: _maps(results[3]),
    notifications: _maps(notifications),
    unreadCount: unreadData is Map ? ((unreadData['count'] as num?)?.toInt() ?? 0) : 0,
  );
});

/// Marks one message read (react-web markNotificationRead).
Future<void> markNotificationRead(ApiClient api, String id) =>
    api.patch('/auth/me/notifications/$id/read');
