import 'dart:convert';

import 'package:flutter/material.dart';

import '../utils/file_download.dart';

/// A reusable tile that shows a file name + size and provides a Download button.
/// Pass [base64Data] directly if already loaded, or [onFetchBase64] to load lazily.
class FileViewerTile extends StatefulWidget {
  const FileViewerTile({
    super.key,
    required this.fileName,
    this.mimeType = 'application/octet-stream',
    this.fileSizeBytes = 0,
    this.base64Data,
    this.onFetchBase64,
    this.accentColor = const Color(0xFF00A896),
  });

  final String fileName;
  final String mimeType;
  final int fileSizeBytes;
  /// Already-loaded base64 string (for small embedded files).
  final String? base64Data;
  /// Async loader for large chunked files.
  final Future<String?> Function()? onFetchBase64;
  final Color accentColor;

  @override
  State<FileViewerTile> createState() => _FileViewerTileState();
}

class _FileViewerTileState extends State<FileViewerTile> {
  bool _downloading = false;

  IconData get _icon {
    final ext = widget.fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf'                    => Icons.picture_as_pdf_rounded,
      'jpg' || 'jpeg' || 'png' || 'gif' || 'webp' => Icons.image_rounded,
      'mp4' || 'mov' || 'avi' || 'mkv' => Icons.videocam_rounded,
      'mp3' || 'wav' || 'aac' => Icons.audiotrack_rounded,
      'doc' || 'docx'         => Icons.description_rounded,
      'ppt' || 'pptx'         => Icons.slideshow_rounded,
      'xls' || 'xlsx'         => Icons.table_chart_rounded,
      'zip' || 'rar'          => Icons.folder_zip_rounded,
      _                       => Icons.insert_drive_file_rounded,
    };
  }

  String get _sizeLabel {
    if (widget.fileSizeBytes <= 0) return '';
    final kb = widget.fileSizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  Future<void> _download() async {
    setState(() => _downloading = true);
    try {
      String? b64 = widget.base64Data;
      if ((b64 == null || b64.isEmpty) && widget.onFetchBase64 != null) {
        b64 = await widget.onFetchBase64!();
      }
      if (b64 == null || b64.isEmpty) {
        if (mounted) _snack('File data not available.');
        return;
      }
      final bytes = base64Decode(b64);
      downloadFile(bytes, widget.fileName, widget.mimeType);
      if (mounted) _snack('Downloading ${widget.fileName}…', ok: true);
    } catch (e) {
      if (mounted) _snack('Download failed: $e');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _snack(String msg, {bool ok = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: ok ? const Color(0xFF16A34A) : null,
        behavior: SnackBarBehavior.floating,
      ));

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: widget.accentColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.2)),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(_icon, color: widget.accentColor, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.fileName,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              overflow: TextOverflow.ellipsis),
          if (_sizeLabel.isNotEmpty)
            Text(_sizeLabel, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ])),
        const SizedBox(width: 8),
        _downloading
            ? SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: widget.accentColor))
            : IconButton(
                icon: Icon(Icons.download_rounded, color: widget.accentColor, size: 20),
                onPressed: _download,
                tooltip: 'Download',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
      ]),
    );
  }
}
