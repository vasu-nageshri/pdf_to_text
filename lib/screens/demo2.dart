import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:read_pdf_text/read_pdf_text.dart';

class PdfOcrScreen extends StatefulWidget {
  const PdfOcrScreen({super.key});

  @override
  State<PdfOcrScreen> createState() => _PdfOcrScreenState();
}

class _PdfOcrScreenState extends State<PdfOcrScreen> {
  File? _pdfFile;
  bool _isProcessing = false;
  double _progress = 0.0;
  String _status = 'No file selected';
  String _extractedText = '';

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _pickPdf() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: false,
      );

      if (result == null || result.files.single.path == null) return;

      setState(() {
        _pdfFile = File(result.files.single.path!);
        _extractedText = '';
        _progress = 0.0;
        _status = 'PDF selected: ${_pdfFile!.path.split('/').last}';
      });
    } catch (e) {
      setState(() {
        _status = 'Error picking PDF: $e';
      });
    }
  }

  Future<void> _startOcr() async {
    if (_pdfFile == null) {
      setState(() {
        _status = 'Please select a PDF first';
      });
      return;
    }

    setState(() {
      _isProcessing = true;
      _progress = 0.0;
      _extractedText = '';
      _status = 'Extracting text from PDF...';
    });

    final stopwatch = Stopwatch()..start();

    try {
      final text = await ReadPdfText.getPDFtext(_pdfFile!.path);
      
      stopwatch.stop();

      setState(() {
        _extractedText = text;
        _status =
            'Completed in ${(stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s';
        _isProcessing = false;
        _progress = 1.0;
      });
    } catch (e) {
      setState(() {
        _status = 'Error extracting text: $e';
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canRun = _pdfFile != null && !_isProcessing;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF Text Extractor'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // TOP CONTROLS
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isProcessing ? null : _pickPdf,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Select PDF'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: canRun ? _startOcr : null,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Extract Text'),
                    ),
                  ),
                ],
              ),
            ),

            // STATUS + PROGRESS
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  if (_isProcessing)
                    LinearProgressIndicator(value: _progress.clamp(0.0, 1.0)),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // RESULT HEADER + COPY BUTTON
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: Row(
                children: [
                  const Text(
                    'Extracted Text',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Copy to clipboard',
                    onPressed: _extractedText.isEmpty
                        ? null
                        : () async {
                            await Clipboard.setData(
                              ClipboardData(text: _extractedText),
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Copied extracted text'),
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.copy),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            // EXTRACTED TEXT VIEW
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border:
                      Border.all(color: Colors.grey.withOpacity(0.5), width: 1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _extractedText.isEmpty
                    ? const Center(
                        child: Text(
                          'Text will appear here after OCR is done.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : SingleChildScrollView(
                        child: SelectableText(
                          _extractedText,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
