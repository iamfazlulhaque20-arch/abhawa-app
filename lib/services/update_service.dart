import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateService {
  static const String _latestReleaseUrl =
      'https://api.github.com/repos/iamfazlulhaque20-arch/abhawa-app/releases/latest';
  static bool _checkedThisSession = false;

  static bool _isNewer(String latestTag, String currentVersion) {
    final latestParts = latestTag
        .replaceFirst(RegExp(r'^v'), '')
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final currentParts = currentVersion
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();

    for (int i = 0; i < 3; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }
    return false;
  }

  static Future<void> checkForUpdate(
    BuildContext context, {
    bool silent = true,
  }) async {
    if (silent && _checkedThisSession) return;
    _checkedThisSession = true;

    try {
      final info = await PackageInfo.fromPlatform();
      final res = await http
          .get(Uri.parse(_latestReleaseUrl))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        if (!silent && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('আপডেট তথ্য পাওয়া যায়নি।')),
          );
        }
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (data['tag_name'] ?? '').toString();
      final rawBody = (data['body'] ?? '').toString().trim();
      final body = rawBody.isNotEmpty
          ? rawBody
          : '• নতুন ফিচার ও পারফরম্যান্স উন্নতি\n• বাগ ফিক্স ও স্থায়িত্ব বৃদ্ধি';
      final assets = (data['assets'] as List?) ?? [];

      if (!_isNewer(tag, info.version)) {
        if (!silent && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'আপনি সর্বশেষ সংস্করণ (v${info.version}) ব্যবহার করছেন।'),
            ),
          );
        }
        return;
      }

      String? apkUrl;
      for (final a in assets) {
        final name = (a['name'] ?? '').toString();
        if (name.endsWith('.apk')) {
          apkUrl = a['browser_download_url']?.toString();
          break;
        }
      }
      if (apkUrl == null || !context.mounted) return;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('নতুন আপডেট পাওয়া গেছে ($tag)'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '✨ নতুন কী কী থাকছে:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(body, style: const TextStyle(fontSize: 13.5)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('পরে করবো'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _downloadAndInstall(context, apkUrl!, tag);
              },
              child: const Text('এখনই আপডেট করুন'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (!silent && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('আপডেট চেক করতে সমস্যা হয়েছে।')),
        );
      }
    }
  }

  static Future<void> _downloadAndInstall(
    BuildContext context,
    String url,
    String tag,
  ) async {
    double progress = 0;
    StateSetter? setDialogState;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          setDialogState = setState;
          final pct = (progress * 100).round();
          return AlertDialog(
            title: const Text('আপডেট ডাউনলোড হচ্ছে...'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: progress > 0 ? progress : null),
                const SizedBox(height: 10),
                Text('$pct% সম্পন্ন হয়েছে'),
              ],
            ),
          );
        },
      ),
    );

    try {
      final client = http.Client();
      final req = http.Request('GET', Uri.parse(url));
      final streamed = await client.send(req);
      final total = streamed.contentLength ?? 0;

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/abhawa-$tag.apk');
      final sink = file.openWrite();
      int received = 0;

      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && setDialogState != null) {
          setDialogState!(() {
            progress = received / total;
          });
        }
      }
      await sink.close();
      client.close();

      if (context.mounted) Navigator.pop(context);
      final result = await OpenFilex.open(file.path);
      if (result.type != ResultType.done) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (context.mounted) Navigator.pop(context);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }
}
