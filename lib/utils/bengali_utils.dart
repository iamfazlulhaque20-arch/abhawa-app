import 'dart:math';
import 'package:flutter/material.dart';

class BengaliUtils {
  static const List<String> _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

  static String toBnNumber(dynamic input) {
    final str = input.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final code = str.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        buffer.write(_bnDigits[code - 48]);
      } else {
        buffer.write(str[i]);
      }
    }
    return buffer.toString();
  }

  static String weekdayBn(int weekday) {
    const days = {
      DateTime.monday: 'সোমবার',
      DateTime.tuesday: 'মঙ্গলবার',
      DateTime.wednesday: 'বুধবার',
      DateTime.thursday: 'বৃহস্পতিবার',
      DateTime.friday: 'শুক্রবার',
      DateTime.saturday: 'শনিবার',
      DateTime.sunday: 'রবিবার',
    };
    return days[weekday] ?? '';
  }

  static String monthBn(int month) {
    const months = [
      '',
      'জানুয়ারি',
      'ফেব্রুয়ারি',
      'মার্চ',
      'এপ্রিল',
      'মে',
      'জুন',
      'জুলাই',
      'আগস্ট',
      'সেপ্টেম্বর',
      'অক্টোবর',
      'নভেম্বর',
      'ডিসেম্বর',
    ];
    if (month < 1 || month > 12) return '';
    return months[month];
  }

  /// Formats ISO or HH:mm string to 12-hour Bengali time (e.g., সকাল ৬:১৫, বিকাল ৫:৩০)
  static String formatTime12hBn(DateTime dt) {
    final hour = dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    String period;
    if (hour >= 4 && hour < 6) {
      period = 'ভোর';
    } else if (hour >= 6 && hour < 12) {
      period = 'সকাল';
    } else if (hour >= 12 && hour < 15) {
      period = 'দুপুর';
    } else if (hour >= 15 && hour < 18) {
      period = 'বিকাল';
    } else if (hour >= 18 && hour < 20) {
      period = 'সন্ধ্যা';
    } else {
      period = 'রাত';
    }
    int h12 = hour % 12;
    if (h12 == 0) h12 = 12;
    return '$period ${toBnNumber(h12)}:${toBnNumber(minute)}';
  }

  static String formatDateBn(DateTime dt) {
    return '${weekdayBn(dt.weekday)}, ${toBnNumber(dt.day)} ${monthBn(dt.month)} ${toBnNumber(dt.year)}';
  }

  /// Bangladesh Revised Bangla Calendar (বাংলা একাডেমি বর্ষপঞ্জি)
  static String formatBanglaDate(DateTime dt) {
    const banglaMonths = [
      'বৈশাখ',
      'জ্যৈষ্ঠ',
      'আষাঢ়',
      'শ্রাবণ',
      'ভাদ্র',
      'আশ্বিন',
      'কার্তিক',
      'অগ্রহায়ণ',
      'পৌষ',
      'মাঘ',
      'ফাল্গুন',
      'চৈত্র',
    ];
    final gYear = dt.year;
    final isLeap = (gYear % 4 == 0 && gYear % 100 != 0) || (gYear % 400 == 0);
    final startOfBanglaYear = DateTime(gYear, 4, 14);
    int bYear = gYear - 593;
    DateTime refStart = startOfBanglaYear;
    if (dt.isBefore(startOfBanglaYear)) {
      bYear -= 1;
      refStart = DateTime(gYear - 1, 4, 14);
    }
    int daysElapsed = dt.difference(refStart).inDays;
    final monthDays = [31, 31, 31, 31, 31, 31, 30, 30, 30, 30, isLeap ? 30 : 29, 30];
    int mIdx = 0;
    while (mIdx < 11 && daysElapsed >= monthDays[mIdx]) {
      daysElapsed -= monthDays[mIdx];
      mIdx++;
    }
    final bDay = daysElapsed + 1;
    return '${toBnNumber(bDay)} ${banglaMonths[mIdx]} ${toBnNumber(bYear)} বঙ্গাব্দ';
  }

  static String weatherLabelBn(int code) {
    if (code == 0) return 'পরিষ্কার আকাশ';
    if (code == 1 || code == 2) return 'আংশিক মেঘলা';
    if (code == 3) return 'মেঘলা আকাশ';
    if (code == 45 || code == 48) return 'কুয়াশাচ্ছন্ন';
    if (code >= 51 && code <= 57) return 'গুঁড়ি গুঁড়ি বৃষ্টি';
    if (code >= 61 && code <= 65) return 'হালকা থেকে মাঝারি বৃষ্টি';
    if (code == 66 || code == 67) return 'হিমশীতল বৃষ্টি';
    if (code >= 80 && code <= 82) return 'ভারী বর্ষণ';
    if (code == 95) return 'বজ্রসহ বৃষ্টি';
    if (code == 96 || code == 99) return 'শিলাবৃষ্টি ও বজ্রপাত';
    return 'পরিবর্তনশীল আবহাওয়া';
  }

  static IconData weatherIcon(int code, {bool isNight = false}) {
    if (code == 0) return isNight ? Icons.nightlight_round : Icons.wb_sunny;
    if (code == 1 || code == 2) {
      return isNight ? Icons.nights_stay : Icons.wb_cloudy;
    }
    if (code == 3) return Icons.cloud;
    if (code == 45 || code == 48) return Icons.foggy;
    if (code >= 51 && code <= 67) return Icons.grain;
    if (code >= 80 && code <= 82) return Icons.water_drop;
    if (code >= 95) return Icons.thunderstorm;
    return Icons.wb_sunny_outlined;
  }

  static String aqiAdviceBn(int usAqi) {
    if (usAqi <= 50) return 'ভালো — নির্মল বাতাস, বাইরে যাওয়া নিরাপদ';
    if (usAqi <= 100) return 'সহনীয় — সংবেদনশীল ব্যক্তিদের সতর্কতা';
    if (usAqi <= 150) return 'সংবেদনশীলদের জন্য অস্বাস্থ্যকর — মাস্ক পরুন';
    if (usAqi <= 200) return 'অস্বাস্থ্যকর — বাইরে গেলে অবশ্যই মাস্ক ব্যবহার করুন';
    if (usAqi <= 300) return 'খুবই অস্বাস্থ্যকর — অপ্রয়োজনে বাইরে যাবেন না';
    return 'ঝুঁকিপূর্ণ — ঘরের ভেতরে অবস্থান করুন';
  }

  static Color aqiColor(int usAqi) {
    if (usAqi <= 50) return Colors.green;
    if (usAqi <= 100) return Colors.amber.shade700;
    if (usAqi <= 150) return Colors.orange;
    if (usAqi <= 200) return Colors.red;
    if (usAqi <= 300) return Colors.purple;
    return Colors.brown.shade900;
  }

  static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) * cos(_deg2rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  static double _deg2rad(double deg) => deg * (pi / 180.0);
}
