import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/location_model.dart';
import '../services/update_service.dart';
import '../widgets/notification_settings_sheet.dart';

class AlertsTab extends StatefulWidget {
  final UserLocation location;
  final VoidCallback onSwitchLocation;

  const AlertsTab({
    super.key,
    required this.location,
    required this.onSwitchLocation,
  });

  @override
  State<AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<AlertsTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _alertTemp = true;
  bool _alertRain = true;
  bool _alertThunder = true;
  bool _alertQuake = true;
  bool _alertCyclone = true;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _normalizePhone(String input) {
    var clean = input.trim().replaceAll(RegExp(r'[\s\-]'), '');
    if (clean.startsWith('+880')) return clean;
    if (clean.startsWith('880')) return '+$clean';
    if (clean.startsWith('01')) return '+88$clean';
    return clean;
  }

  Future<void> _subscribe() async {
    if (!_formKey.currentState!.validate()) return;
    if (!AppConfig.isSupabaseConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Supabase কনফিগার করা হয়নি। --dart-define দিয়ে বিল্ড করুন।'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final phone = _normalizePhone(_phoneCtrl.text);
      await Supabase.instance.client.rpc('upsert_subscriber', params: {
        'p_name': _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
        'p_phone': phone,
        'p_district': widget.location.district,
        'p_upazila': widget.location.upazila,
        'p_latitude': widget.location.latitude,
        'p_longitude': widget.location.longitude,
        'p_alert_temp': _alertTemp,
        'p_alert_rain': _alertRain,
        'p_alert_thunder': _alertThunder,
        'p_alert_quake': _alertQuake,
        'p_alert_cyclone': _alertCyclone,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ এসএমএস এলার্ট সাবস্ক্রিপশন সফলভাবে সংরক্ষিত হয়েছে!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ত্রুটি হয়েছে: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _unsubscribe() async {
    final phone = _normalizePhone(_phoneCtrl.text);
    if (!RegExp(r'^\+8801[3-9]\d{8}$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক ১১ সংখ্যার মোবাইল নম্বর দিন')),
      );
      return;
    }
    if (!AppConfig.isSupabaseConfigured) return;

    setState(() => _submitting = true);
    try {
      await Supabase.instance.client
          .rpc('unsubscribe_by_phone', params: {'p_phone': phone});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সাবস্ক্রিপশন বাতিল করা হয়েছে।')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('বাতিল করতে সমস্যা হয়েছে: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.notifications_active, color: Colors.teal),
            title: const Text('অ্যাপ ব্যাকগ্রাউন্ড নোটিফিকেশন সেটিংস'),
            subtitle: const Text('ফোনে অটোমেটিক পুশ/লোকাল এলার্ম চালু বা বন্ধ করুন'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => const NotificationSettingsSheet(),
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.system_update, color: Colors.blue),
            title: const Text('আপডেট চেক করুন'),
            subtitle: const Text('নতুন সংস্করণ (GitHub Release) যাচাই করুন'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => UpdateService.checkForUpdate(context, silent: false),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                '১০০% ফ্রি এসএমএস (SMS) এলার্ট সাবস্ক্রিপশন',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade700,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'সর্বদা ফ্রি',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'ইন্টারনেট না থাকলেও জরুরি দুর্যোগের সময় আপনার মোবাইলে এসএমএস পৌঁছে যাবে।',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 14),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'আপনার নাম (ঐচ্ছিক)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'মোবাইল নম্বর (01XXXXXXXXX)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone_android),
                ),
                validator: (val) {
                  final norm = _normalizePhone(val ?? '');
                  if (!RegExp(r'^\+8801[3-9]\d{8}$').hasMatch(norm)) {
                    return 'সঠিক বাংলাদেশি মোবাইল নম্বর দিন (যেমন: 017XXXXXXXX)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Colors.grey.shade400),
                ),
                leading: const Icon(Icons.location_on, color: Colors.teal),
                title: Text(
                    '${widget.location.upazila}, ${widget.location.district}'),
                subtitle: const Text('অবস্থান পরিবর্তন করতে ট্যাপ করুন'),
                trailing: const Icon(Icons.edit_location_alt),
                onTap: widget.onSwitchLocation,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('তাপমাত্রা হঠাৎ কমে/বেড়ে যাওয়া ও শৈত্য/তাপপ্রবাহ'),
                value: _alertTemp,
                onChanged: (v) => setState(() => _alertTemp = v),
              ),
              SwitchListTile(
                title: const Text('বৃষ্টির সতর্কতা (≥ ৬০%)'),
                value: _alertRain,
                onChanged: (v) => setState(() => _alertRain = v),
              ),
              SwitchListTile(
                title: const Text('বজ্রপাত সতর্কতা'),
                value: _alertThunder,
                onChanged: (v) => setState(() => _alertThunder = v),
              ),
              SwitchListTile(
                title: const Text('ভূমিকম্প সতর্কতা (≥ ৪.০ মাত্রা)'),
                value: _alertQuake,
                onChanged: (v) => setState(() => _alertQuake = v),
              ),
              SwitchListTile(
                title: const Text('বঙ্গোপসাগরে লঘুচাপ / নিম্নচাপ / ঘূর্ণিঝড়'),
                value: _alertCyclone,
                onChanged: (v) => setState(() => _alertCyclone = v),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _submitting ? null : _subscribe,
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sms),
                label: const Text('ফ্রি সাবস্ক্রিপশন করুন / আপডেট করুন'),
              ),
              const SizedBox(height: 8),
              const Text(
                'এই SMS সতর্কতা সেবাটি সবার জন্য সম্পূর্ণ এবং সর্বদা ফ্রি—কোনো চার্জ নেই।',
                style: TextStyle(
                    fontSize: 12,
                    color: Colors.green,
                    fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _submitting ? null : _unsubscribe,
                child: const Text(
                  'সাবস্ক্রিপশন বাতিল করুন (Unsubscribe)',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'গোপনীয়তা নীতি: আপনার মোবাইল নম্বর শুধুমাত্র আবহাওয়া ও দুর্যোগ সতর্কতা পাঠানোর জন্য সংরক্ষিত থাকবে এবং অন্য কারো সাথে শেয়ার করা হবে না।',
                style: TextStyle(fontSize: 11, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
