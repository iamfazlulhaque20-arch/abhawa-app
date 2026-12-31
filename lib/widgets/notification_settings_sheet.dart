import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';

class NotificationSettingsSheet extends StatefulWidget {
  const NotificationSettingsSheet({super.key});

  @override
  State<NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState extends State<NotificationSettingsSheet> {
  bool _temp = true;
  bool _rain = true;
  bool _thunder = true;
  bool _quake = true;
  bool _cyclone = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _temp = prefs.getBool('notif_temp') ?? true;
      _rain = prefs.getBool('notif_rain') ?? true;
      _thunder = prefs.getBool('notif_thunder') ?? true;
      _quake = prefs.getBool('notif_quake') ?? true;
      _cyclone = prefs.getBool('notif_cyclone') ?? true;
      _loading = false;
    });
  }

  Future<void> _save(String key, bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, val);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: _loading
          ? const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ব্যাকগ্রাউন্ড নোটিফিকেশন সেটিংস',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'প্রতি ৩০ মিনিট পর পর আপনার ফোনে স্বয়ংক্রিয়ভাবে আবহাওয়া ও দুর্যোগ যাচাই করা হয়।',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  title: const Text('তাপপ্রবাহ / শৈত্যপ্রবাহ ও তাপমাত্রা হ্রাস'),
                  value: _temp,
                  onChanged: (v) {
                    setState(() => _temp = v);
                    _save('notif_temp', v);
                  },
                ),
                SwitchListTile(
                  title: const Text('বৃষ্টির সতর্কতা (≥ ৬০%)'),
                  value: _rain,
                  onChanged: (v) {
                    setState(() => _rain = v);
                    _save('notif_rain', v);
                  },
                ),
                SwitchListTile(
                  title: const Text('বজ্রপাত ও কালবৈশাখী সতর্কতা'),
                  value: _thunder,
                  onChanged: (v) {
                    setState(() => _thunder = v);
                    _save('notif_thunder', v);
                  },
                ),
                SwitchListTile(
                  title: const Text('ভূমিকম্প সতর্কতা (≥ ৪.০ মাত্রা)'),
                  value: _quake,
                  onChanged: (v) {
                    setState(() => _quake = v);
                    _save('notif_quake', v);
                  },
                ),
                SwitchListTile(
                  title: const Text('বঙ্গোপসাগরে নিম্নচাপ / ঘূর্ণিঝড়'),
                  value: _cyclone,
                  onChanged: (v) {
                    setState(() => _cyclone = v);
                    _save('notif_cyclone', v);
                  },
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await NotificationService.sendTestNotification();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('টেস্ট নোটিফিকেশন পাঠানো হয়েছে!'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.notifications_active),
                  label: const Text('টেস্ট নোটিফিকেশন পাঠান'),
                ),
              ],
            ),
    );
  }
}
