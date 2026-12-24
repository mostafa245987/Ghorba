import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'notifications.dart';

/// Opens an external link (e.g. Google Maps or website) in the browser/app.
Future<void> openExternalLink(
  BuildContext context,
  String rawUrl, {
  String failMessage = 'تعذر فتح الرابط',
}) async {
  final trimmed = rawUrl.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http')) {
    AppNotifications.showToast(context, failMessage, isError: true);
    return;
  }
  try {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
    if (!launched && context.mounted) {
      AppNotifications.showToast(context, failMessage, isError: true);
    }
  } catch (_) {
    if (context.mounted) {
      AppNotifications.showToast(context, failMessage, isError: true);
    }
  }
}
