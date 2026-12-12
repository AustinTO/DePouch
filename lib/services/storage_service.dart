import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_log.dart';
import '../models/pouch_profile.dart';

/// Local-first persistence for user profile and daily pouch logs.
class StorageService {
  static const _profileKey = 'depouch_profile_v1';
  static const _logsKey = 'depouch_daily_logs_v1';

  Future<PouchProfile?> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return PouchProfile.decode(prefs.getString(_profileKey));
  }

  Future<void> saveProfile(PouchProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, profile.encode());
  }

  Future<List<DailyLog>> loadLogs() async {
    final prefs = await SharedPreferences.getInstance();
    return DailyLog.decodeList(prefs.getString(_logsKey));
  }

  Future<void> saveLogs(List<DailyLog> logs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_logsKey, DailyLog.encodeList(logs));
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileKey);
    await prefs.remove(_logsKey);
  }
}
