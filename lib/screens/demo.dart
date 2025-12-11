import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:read_pdf_text/read_pdf_text.dart';

class VaccinationValidatorScreen extends StatefulWidget {
  @override
  State<VaccinationValidatorScreen> createState() =>
      _VaccinationValidatorScreenState();
}

class _VaccinationValidatorScreenState
    extends State<VaccinationValidatorScreen> {
  File? selectedPdf;
  String resultMessage = "";
  String rawPdfText = "";
  
  bool showProgress = false;
  Map<String, dynamic> extractedData = {};
  bool hasValidated = false;
  int processingTimeMs = 0;

  // Organizer settings (in real app these come from backend)
  bool requiresCoggins = true; // always required
  bool requiresHealthCertificate = false;
  String vaccinationCompliance = "6-month";
  // options: "none", "6-month", "12-month"

  // Horse profile (normally from backend)
  String horseMicrochip = "12345678901";

  Future<void> pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      setState(() {
        selectedPdf = File(result.files.first.path!);
      });
    }
  }

  Future<void> validatePdf() async {
    if (selectedPdf == null) return;

    setState(() {
      showProgress = true;
      hasValidated = false;
    });

    final startTime = DateTime.now();
    
    final text = await extractPdfText(selectedPdf!);
    final extracted = parseFields(text);
    final result = validateDoc(extracted);

    final endTime = DateTime.now();
    final duration = endTime.difference(startTime).inMilliseconds;

    setState(() {
      rawPdfText = text;
      extractedData = extracted;
      resultMessage = result;
      processingTimeMs = duration;
      showProgress = false;
      hasValidated = true;
    });
  }

  Future<String> extractPdfText(File file) async {
    try {
      final text = await ReadPdfText.getPDFtext(file.path);
      return text;
    } catch (e) {
      return "";
    }
  }

  /// Extract fields from the dummy PDF
  Map<String, dynamic> parseFields(String text) {
    String microchip =
        RegExp(r'Microchip: \s*(.*)').firstMatch(text)?.group(1)?.trim() ??
        "";

    DateTime? d1 = parseDate(
      RegExp(r'6 month Equine Flu-Rhino Vaccination\s*(.*)').firstMatch(text)?.group(1),
    );
    DateTime? d2 = parseDate(
      RegExp(r'Dose 2:\s*(.*)').firstMatch(text)?.group(1),
    );
    DateTime? booster = parseDate(
      RegExp(r'Booster:\s*(.*)').firstMatch(text)?.group(1),
    );

    return {
      "microchip": microchip,
      "dose1": d1,
      "dose2": d2,
      "booster": booster,
    };
  }

  DateTime? parseDate(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw.trim());
  }

  /// Validates based on organizer settings
  String validateDoc(Map<String, dynamic> data) {
    // Microchip match
    if (data["microchip"] != horseMicrochip) {
      return "❌ Rejected: Microchip does not match horse profile";
    }

    // Vaccination rule optional
    if (vaccinationCompliance == "none") {
      return "✔ Accepted: Vaccination proof not required";
    }

    // Extract last vaccination date (Booster is latest)
    final lastVaccination = data["booster"];
    if (lastVaccination == null) {
      return "❌ Rejected: Could not find vaccination date";
    }

    final showDate = DateTime.now(); // Usually selected by user

    final diff = showDate.difference(lastVaccination).inDays;

    // 6-month rule
    if (vaccinationCompliance == "6-month" && diff > 180) {
      return "❌ Rejected: Vaccination out of compliance (older than 6 months)";
    }

    // 12-month rule
    if (vaccinationCompliance == "12-month" && diff > 365) {
      return "❌ Rejected: Vaccination out of compliance (older than 12 months)";
    }

    return "✔ Accepted: Vaccination is valid and compliant";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Vaccination Certificate Validator"),
        backgroundColor: Colors.blue[700],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          

            // Upload Section
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.upload_file, color: Colors.green[700]),
                        SizedBox(width: 8),
                        Text(
                          "Document Upload",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: pickPdf,
                      icon: Icon(Icons.attach_file),
                      label: Text("Upload Vaccination PDF"),
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                    if (selectedPdf != null) ...[
                      SizedBox(height: 12),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green[200]!),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Colors.green[700],
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                "File: ${selectedPdf!.path.split('/').last}",
                                style: TextStyle(fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            SizedBox(height: 20),

            // Validate Button
            ElevatedButton.icon(
              onPressed: selectedPdf != null ? validatePdf : null,
              icon: Icon(Icons.verified_user),
              label: Text("Validate Document"),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.blue[700],
                disabledBackgroundColor: Colors.grey[300],
                textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),

            SizedBox(height: 20),

            if (showProgress)
              Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text(
                      "Processing document...",
                      style: TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),

            // Extracted Data Section
            if (hasValidated && extractedData.isNotEmpty) ...[
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.description, color: Colors.purple[700]),
                          SizedBox(width: 8),
                          Text(
                            "Extracted Data",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 24),
                      _buildDataRow(
                        "Microchip Number:",
                        extractedData["microchip"] ?? "Not Found",
                        extractedData["microchip"] == horseMicrochip,
                      ),
                      SizedBox(height: 8),
                      _buildDataRow(
                        "Dose 1 Date:",
                        extractedData["dose1"] != null
                            ? _formatDate(extractedData["dose1"])
                            : "Not Found",
                        extractedData["dose1"] != null,
                      ),
                      SizedBox(height: 8),
                      _buildDataRow(
                        "Dose 2 Date:",
                        extractedData["dose2"] != null
                            ? _formatDate(extractedData["dose2"])
                            : "Not Found",
                        extractedData["dose2"] != null,
                      ),
                      SizedBox(height: 8),
                      _buildDataRow(
                        "Booster Date:",
                        extractedData["booster"] != null
                            ? _formatDate(extractedData["booster"])
                            : "Not Found",
                        extractedData["booster"] != null,
                      ),
                      if (extractedData["booster"] != null) ...[
                        SizedBox(height: 8),
                        _buildDataRow(
                          "Days Since Booster:",
                          "${DateTime.now().difference(extractedData["booster"]).inDays} days",
                          DateTime.now()
                                  .difference(extractedData["booster"])
                                  .inDays <=
                              (vaccinationCompliance == "6-month" ? 180 : 365),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),
            ],

            // Validation Result
            if (resultMessage.isNotEmpty)
              Card(
                elevation: 6,
                child: Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: resultMessage.startsWith("✔")
                        ? Colors.green[50]
                        : Colors.red[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: resultMessage.startsWith("✔")
                          ? Colors.green[700]!
                          : Colors.red[700]!,
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            resultMessage.startsWith("✔")
                                ? Icons.check_circle
                                : Icons.cancel,
                            color: resultMessage.startsWith("✔")
                                ? Colors.green[700]
                                : Colors.red[700],
                            size: 32,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              resultMessage,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: resultMessage.startsWith("✔")
                                    ? Colors.green[900]
                                    : Colors.red[900],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (processingTimeMs > 0) ...[
                        SizedBox(height: 12),
                        Divider(),
                        SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.access_time,
                              size: 16,
                              color: Colors.grey[700],
                            ),
                            SizedBox(width: 6),
                            Text(
                              "Processing Time: ${processingTimeMs}ms (${(processingTimeMs / 1000).toStringAsFixed(2)}s)",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // Raw PDF Text Section
            if (rawPdfText.isNotEmpty) ...[
              SizedBox(height: 16),
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.text_snippet, color: Colors.grey[700]),
                          SizedBox(width: 8),
                          Text(
                            "Raw PDF Text",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 24),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            rawPdfText,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDataRow(String label, String value, bool isValid) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isValid ? Icons.check_circle : Icons.error,
          color: isValid ? Colors.green[700] : Colors.red[700],
          size: 20,
        ),
        SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[700],
                  fontSize: 13,
                ),
              ),
              Text(
                value,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}";
  }
}
