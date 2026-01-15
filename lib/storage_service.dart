import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _bookingsKey = 'bookings_data';
  static const String _bookingsFile = 'bookings.json';

  static Future<void> saveBookings(List<Map<String, dynamic>> bookings) async {
    try {
      final String jsonString = json.encode(bookings);
      
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        final success = await prefs.setString(_bookingsKey, jsonString);
      } else {
        final file = await _getBookingsFile();
        await file.writeAsString(jsonString);
      }
    } catch (e, stackTrace) {
      print('❌ ERROR in saveBookings: $e');
      print(stackTrace);
    }
  }

  static Future<List<Map<String, dynamic>>> loadBookings() async {
    try {
      String? jsonString;

      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        // Check if key exists
        if (!prefs.containsKey(_bookingsKey)) {
          print('⚠️ DEBUG: Key "$_bookingsKey" NOT FOUND in SharedPreferences.');
          return [];
        }
        jsonString = prefs.getString(_bookingsKey);
      } else {
        final file = await _getBookingsFile();
        if (await file.exists()) {
          jsonString = await file.readAsString();
        } else {
          print('⚠️ DEBUG: File does not exist.');
        }
      }

      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> decoded = json.decode(jsonString);
        return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e, stackTrace) {
      print('❌ ERROR in loadBookings: $e');
      print(stackTrace);
    }

    return [];
  }

  static Future<File> _getBookingsFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_bookingsFile');
  }
}