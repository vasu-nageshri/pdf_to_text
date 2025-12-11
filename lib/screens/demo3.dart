import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:file_picker/file_picker.dart';

class PdfToTextScreen2 extends StatefulWidget {
  const PdfToTextScreen2({super.key});

  @override
  State<PdfToTextScreen2> createState() => _PdfToTextScreen2State();
}

class _PdfToTextScreen2State extends State<PdfToTextScreen2> {
  String _extractedText = '';
  bool _isLoading = false;
  Map<String, String?> _extractedFields = {};
  Duration _processingTime = Duration.zero;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF to Text'),
        backgroundColor: Colors.blue,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickAndProcessPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Pick PDF File'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 20),
            if (_isLoading)
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Processing PDF...'),
                  ],
                ),
              ),
            if (!_isLoading && _processingTime.inMilliseconds > 0)
              Card(
                elevation: 1,
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.timer, size: 20, color: Colors.green),
                      const SizedBox(width: 8),
                      Text(
                        'Processing Time: ${_processingTime.inSeconds}.${(_processingTime.inMilliseconds % 1000).toString().padLeft(3, '0')}s',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!_isLoading && _processingTime.inMilliseconds > 0)
              const SizedBox(height: 12),
            if (!_isLoading && _extractedFields.isNotEmpty)
              Card(
                elevation: 2,
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Extracted Information',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Divider(),
                      _buildFieldRow('Certificate Number', _extractedFields['certificateNumber']),
                      _buildFieldRow('Inspection Date', _extractedFields['inspectionDate']),
                      _buildFieldRow('Issue Date', _extractedFields['issueDate']),
                    ],
                  ),
                ),
              ),
            if (!_isLoading && _extractedFields.isNotEmpty)
              const SizedBox(height: 16),
            if (!_isLoading && _extractedText.isNotEmpty)
              Expanded(
                child: Card(
                  elevation: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Full Extracted Text',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(
                            _extractedText,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!_isLoading && _extractedText.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    'No text extracted yet.\nPick a PDF file to start.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndProcessPdf() async {
    try {
      // Pick PDF file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.files.single.path == null) {
        return;
      }

      setState(() {
        _isLoading = true;
        _extractedText = '';
        _processingTime = Duration.zero;
      });

      final startTime = DateTime.now();
      final pdfFile = File(result.files.single.path!);

      // Convert PDF to images
      final images = await convertPdfToImages(pdfFile);

      // Extract text from each image
      final StringBuffer allText = StringBuffer();
      for (int i = 0; i < images.length; i++) {
        final text = await extractTextFromImage(images[i]);
        if (text != null && text.isNotEmpty) {
          allText.writeln('--- Page ${i + 1} ---\n');
          allText.writeln(text);
          allText.writeln();
        }
      }

      final endTime = DateTime.now();
      final processingTime = endTime.difference(startTime);

      setState(() {
        _extractedText = allText.toString().trim();
        _extractedFields = _validateAndExtractFields(_extractedText);
        _processingTime = processingTime;
        _isLoading = false;
      });

      if (_extractedText.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No text found in PDF')),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<String?> extractTextFromImage(File imageFile) async {
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final inputImage = InputImage.fromFile(imageFile);
    final recognizedText = await textRecognizer.processImage(inputImage);
    String extractedText = recognizedText.text;
    textRecognizer.close();
    return extractedText;
  }

  // Convert PDF to images using printing package
  Future<List<File>> convertPdfToImages(File pdfFile) async {
    final List<File> images = [];

    // Read PDF bytes
    final Uint8List pdfBytes = await pdfFile.readAsBytes();

    // Directory to store images
    final tempDir = await getTemporaryDirectory();

    // Rasterize each page
    int pageNumber = 1;
    await for (final page in Printing.raster(pdfBytes, dpi: 300)) {
      final image = await page.toPng();
      final imageFile = File("${tempDir.path}/pdf_page_$pageNumber.png");
      await imageFile.writeAsBytes(image);
      images.add(imageFile);
      pageNumber++;
    }

    return images;
  }

  // Extract specific fields from text
  Map<String, String?> _validateAndExtractFields(String text) {
    final Map<String, String?> fields = {};

    // Extract Certificate Number
    // Patterns: "CERTIFICATE NUMBER: 12345", "Certificate No: ABC123", etc.
    final certNumberPatterns = [
      RegExp(r'CERTIFICATE\s*(?:NUMBER|NO\.?|#)\s*:?\s*([A-Z0-9\-]+)', caseSensitive: false),
      RegExp(r'CERT\.?\s*(?:NUMBER|NO\.?|#)\s*:?\s*([A-Z0-9\-]+)', caseSensitive: false),
    ];
    
    for (var pattern in certNumberPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null && match.group(1) != null) {
        fields['certificateNumber'] = match.group(1)!.trim();
        break;
      }
    }

    // Extract Inspection Date
    // Patterns: "INSPECTION DATE: 01/15/2024", "Inspected on: 2024-01-15", etc.
    final inspectionDatePatterns = [
      RegExp(r'INSPECTION\s*DATE\s*:?\s*(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})', caseSensitive: false),
      RegExp(r'INSPECTED\s*(?:ON)?\s*:?\s*(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})', caseSensitive: false),
      RegExp(r'INSPECTION\s*DATE\s*:?\s*(\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2})', caseSensitive: false),
    ];
    
    for (var pattern in inspectionDatePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null && match.group(1) != null) {
        fields['inspectionDate'] = match.group(1)!.trim();
        break;
      }
    }

    // Extract Issue Date
    // Patterns: "ISSUE DATE: 01/20/2024", "Issued: 2024-01-20", "Date of Issue:", etc.
    final issueDatePatterns = [
      RegExp(r'ISSUE\s*DATE\s*:?\s*(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})', caseSensitive: false),
      RegExp(r'ISSUED\s*(?:ON)?\s*:?\s*(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})', caseSensitive: false),
      RegExp(r'DATE\s*OF\s*ISSUE\s*:?\s*(\d{1,2}[\/\-]\d{1,2}[\/\-]\d{2,4})', caseSensitive: false),
      RegExp(r'ISSUE\s*DATE\s*:?\s*(\d{4}[\/\-]\d{1,2}[\/\-]\d{1,2})', caseSensitive: false),
    ];
    
    for (var pattern in issueDatePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null && match.group(1) != null) {
        fields['issueDate'] = match.group(1)!.trim();
        break;
      }
    }

    return fields;
  }

  // Build field row widget
  Widget _buildFieldRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          Expanded(
            child: value != null && value.isNotEmpty
                ? Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          value,
                          style: const TextStyle(fontSize: 15),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade400, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Not found',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.red.shade400,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
