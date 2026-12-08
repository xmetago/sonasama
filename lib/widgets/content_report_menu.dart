import 'package:flutter/material.dart';

import '../models/registration_model.dart';
import '../services/content_report_store.dart';
import '../services/hive_database_service.dart';
import '../theme/seyir_tokens.dart';
import 'shared/app_snack.dart';

/// Haykır, dava ve yorum menülerindeki şikayet (ve varsa engelle) eylemi.
class ContentReportMenuButton extends StatelessWidget {
  const ContentReportMenuButton({
    super.key,
    required this.contentType,
    required this.contentId,
    this.authorEmail,
    this.reporterEmail,
    this.summary,
  });

  final String contentType;
  final String contentId;
  final String? authorEmail;
  final String? reporterEmail;
  final String? summary;

  @override
  Widget build(BuildContext context) {
    if (contentId.trim().isEmpty) return const SizedBox.shrink();
    final palette = SeyirPalette.of(context);
    final author = _resolveAuthor();
    final reporter = _resolveReporter();
    final canBlock = author != null &&
        reporter != null &&
        author.id.isNotEmpty &&
        author.id != reporter.id;

    return PopupMenuButton<String>(
      tooltip: 'İçerik seçenekleri',
      icon: Icon(Icons.more_horiz, color: palette.textSecondary),
      onSelected: (value) {
        if (value == 'report') {
          _report(context);
        } else if (value == 'block' && canBlock) {
          _block(context, reporter: reporter, author: author);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem<String>(
          value: 'report',
          child: Text('Şikayet et'),
        ),
        if (canBlock)
          const PopupMenuItem<String>(
            value: 'block',
            child: Text('Kullanıcıyı engelle'),
          ),
      ],
    );
  }

  RegistrationModel? _resolveAuthor() {
    final raw = authorEmail?.trim() ?? '';
    if (raw.isEmpty) return null;
    return HiveDatabaseService.getRegistrationByEmail(raw) ??
        HiveDatabaseService.getRegistrationByJudgeName(raw);
  }

  RegistrationModel? _resolveReporter() {
    final raw = reporterEmail?.trim() ?? '';
    if (raw.isEmpty) return null;
    return HiveDatabaseService.getRegistrationByEmail(raw) ??
        HiveDatabaseService.getRegistrationByJudgeName(raw);
  }

  Future<void> _report(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _ReportReasonDialog(),
    );
    if (reason == null || reason.isEmpty) return;
    if (!context.mounted) return;
    await ContentReportStore.add(
      contentType: contentType,
      contentId: contentId,
      reason: reason,
      reporterEmail: reporterEmail,
      authorEmail: authorEmail,
      summary: summary,
    );
    if (!context.mounted) return;
    showAppSnack(context, 'Şikayetiniz alındı.');
  }

  Future<void> _block(
    BuildContext context, {
    required RegistrationModel reporter,
    required RegistrationModel author,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kullanıcıyı engelle'),
        content: Text(
          '${author.judgeName} engellensin mi?',
          style: SeyirPalette.of(context).body(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await HiveDatabaseService.blockUser(reporter.id, author.id);
    if (!context.mounted) return;
    showAppSnack(context, '${author.judgeName} engellendi.');
  }
}

class _ReportReasonDialog extends StatefulWidget {
  const _ReportReasonDialog();

  @override
  State<_ReportReasonDialog> createState() => _ReportReasonDialogState();
}

class _ReportReasonDialogState extends State<_ReportReasonDialog> {
  String _reason = ContentReportStore.reasons.first;

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return AlertDialog(
      title: Text('Şikayet et', style: palette.title()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final reason in ContentReportStore.reasons)
            RadioListTile<String>(
              value: reason,
              groupValue: _reason,
              contentPadding: EdgeInsets.zero,
              title: Text(reason, style: palette.body()),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _reason = value);
              },
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_reason),
          child: const Text('Gönder'),
        ),
      ],
    );
  }
}
