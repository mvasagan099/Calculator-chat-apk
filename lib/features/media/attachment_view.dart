import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/security/local_retention.dart';
import '../../core/security/private_media_files.dart';
import '../../core/widgets/actions.dart';
import '../../providers/app_providers.dart';
import 'document_viewer.dart';
import 'expiring_attachment_view.dart';
import 'media_service.dart';
import '../vault/save_to_vault_action.dart';

class AttachmentView extends ConsumerStatefulWidget {
  const AttachmentView({
    super.key,
    required this.client,
    required this.attachment,
    required this.kind,
    this.expiresAt,
  });

  final SupabaseClient client;
  final Map<String, dynamic> attachment;
  final String kind;
  final DateTime? expiresAt;

  @override
  ConsumerState<AttachmentView> createState() => _AttachmentViewState();
}

class _AttachmentViewState extends ConsumerState<AttachmentView> {
  DateTime? get _attachmentExpiry {
    final media = attachmentDeadline(attachment);
    final message = DateTime.tryParse(attachment['expires_at']?.toString() ?? '');
    if (media == null) return message;
    return message != null && message.isBefore(media) ? message : media;
  }

  bool get _canUsePrivateMedia {
    if (!mounted) return false;
    try {
      final lock = ref.read(lockProvider);
      final auth = ref.read(authServiceProvider);
      return lock.unlocked &&
          auth?.signedIn == true &&
          auth?.deviceAuthorized == true;
    } catch (_) {
      return false;
    }
  }

  MediaService _media() => MediaService(
    widget.client,
    canUseLocalCache: () => _canUsePrivateMedia,
  );

  Map<String, dynamic> get attachment => {
    ...widget.attachment,
    if (widget.expiresAt != null)
      'expires_at': widget.expiresAt!.toUtc().toIso8601String(),
  };

  double? downloadProgress;
  bool downloading = false;
  bool downloadFailed = false;

  IconData _fileIcon(String? filename) {
    final ext = filename?.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => Icons.picture_as_pdf,
      'txt' => Icons.description,
      'zip' => Icons.folder_zip,
      'vcf' => Icons.contact_page,
      _ => Icons.insert_drive_file,
    };
  }

  Future<void> openDocument() async {
    final a = attachment;
    if (visualAttachmentExpired(a, DateTime.now())) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Document expired')));
      return;
    }

    final filename = a['filename'] as String? ?? 'document';
    final ext = filename.split('.').last.toLowerCase();

    if (ext == 'txt') {
      setState(() {
        downloading = true;
        downloadFailed = false;
        downloadProgress = 0;
      });
      Uint8List bytes;
      try {
        bytes = await _media().download(
          a,
          onProgress: (p) {
            if (mounted) setState(() => downloadProgress = p);
          },
        );
      } catch (_) {
        if (mounted) setState(() => downloadFailed = true);
        rethrow;
      } finally {
        if (mounted) setState(() => downloading = false);
      }
      if (!_canUsePrivateMedia ||
          (_attachmentExpiry != null && !_attachmentExpiry!.isAfter(DateTime.now()))) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      final text = utf8.decode(bytes, allowMalformed: true);
      bytes.fillRange(0, bytes.length, 0);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TextDocumentViewer(
            filename: filename,
            content: text,
            expiresAt: _attachmentExpiry,
          ),
        ),
      );
      return;
    }

    setState(() {
      downloading = true;
      downloadFailed = false;
      downloadProgress = 0;
    });
    Uint8List bytes;
    try {
      bytes = await _media().download(
        a,
        onProgress: (p) {
          if (mounted) setState(() => downloadProgress = p);
        },
      );
    } catch (_) {
      if (mounted) setState(() => downloadFailed = true);
      rethrow;
    } finally {
      if (mounted) setState(() => downloading = false);
    }
    if (!_canUsePrivateMedia ||
        (_attachmentExpiry != null && !_attachmentExpiry!.isAfter(DateTime.now()))) {
      bytes.fillRange(0, bytes.length, 0);
      return;
    }
    final file = await PrivateMediaFiles().save(
      bytes,
      extension: ext,
      expiresAt: _attachmentExpiry,
    );
    try {
      if (!_canUsePrivateMedia ||
          (_attachmentExpiry != null && !_attachmentExpiry!.isAfter(DateTime.now()))) {
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } finally {
      bytes.fillRange(0, bytes.length, 0);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> downloadAndShare() async {
    if (downloading) return;
    setState(() {
      downloading = true;
      downloadFailed = false;
      downloadProgress = 0;
    });
    final a = attachment;
    late final Uint8List bytes;
    try {
      bytes = await _media().download(
        a,
        onProgress: (value) {
          if (mounted) setState(() => downloadProgress = value);
        },
      );
    } catch (_) {
      if (mounted) setState(() => downloadFailed = true);
      rethrow;
    } finally {
      if (mounted) setState(() => downloading = false);
    }
    if (!_canUsePrivateMedia ||
        (_attachmentExpiry != null && !_attachmentExpiry!.isAfter(DateTime.now()))) {
      bytes.fillRange(0, bytes.length, 0);
      return;
    }
    final file = await PrivateMediaFiles().save(
      bytes,
      extension: (a['filename'] as String).split('.').last,
      expiresAt: _attachmentExpiry,
    );
    try {
      if (!_canUsePrivateMedia ||
          (_attachmentExpiry != null && !_attachmentExpiry!.isAfter(DateTime.now()))) {
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } finally {
      bytes.fillRange(0, bytes.length, 0);
      if (await file.exists()) await file.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    if (visualAttachmentExpired(a, DateTime.now())) {
      return const Text('Media expired');
    }

    final isVisual = widget.kind == 'image' || widget.kind == 'video';
    final isDocument = widget.kind == 'file';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (downloading) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(value: downloadProgress),
                ),
                if (downloadProgress != null && downloadProgress! > 0) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${(downloadProgress! * 100).toInt()}%',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ],
            ),
          ),
        ],
        if (downloadFailed) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: 14,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 4),
                Text(
                  'Download failed',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    setState(() => downloadFailed = false);
                    act(context, isDocument ? openDocument : downloadAndShare);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ],
        if (isVisual)
          ExpiringAttachmentView(
            key: ValueKey(a['media_expires_at']),
            client: widget.client,
            attachment: a,
            kind: widget.kind,
          ),
        if (isDocument)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: downloading ? null : () => act(context, openDocument),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    _fileIcon(a['filename']),
                    size: 32,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          a['filename'] ?? 'Document',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${((a['size_bytes'] as num? ?? 0) / 1024).ceil()} KB',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open document',
                    icon: const Icon(Icons.open_in_new, size: 20),
                    onPressed: downloading
                        ? null
                        : () => act(context, openDocument),
                  ),
                ],
              ),
            ),
          )
        else
          Text(a['filename'], maxLines: 1, overflow: TextOverflow.ellipsis),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isDocument) ...[
              Text(
                '${((a['size_bytes'] as num) / 1024).ceil()} KB',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            IconButton(
              tooltip: 'Save to Private Vault',
              icon: const Icon(Icons.lock_outline, size: 18),
              onPressed: () => act(context, () => saveChatAttachmentToVault(
                context: context,
                ref: ref,
                client: widget.client,
                attachment: attachment,
              )),
            ),
            IconButton(
              tooltip: 'Download and share',
              icon: const Icon(Icons.ios_share, size: 18),
              onPressed: () => act(context, downloadAndShare),
            ),
          ],
        ),
      ],
    );
  }
}
