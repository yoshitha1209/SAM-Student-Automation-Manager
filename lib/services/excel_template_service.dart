import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';

import '../models/admin_user_type.dart';

/// Generates `.xlsx` templates and shares them (works on mobile/desktop/web via [XFile.fromData]).
class ExcelTemplateService {
  ExcelTemplateService._();

  static Uint8List buildTemplateBytes(AdminUserType type) {
    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];

    switch (type) {
      case AdminUserType.student:
        sheet.appendRow([
          TextCellValue('name'),
          TextCellValue('email'),
          TextCellValue('password'),
          TextCellValue('roles'),
          TextCellValue('classIds'),
          TextCellValue('section'),
        ]);
        sheet.appendRow([
          TextCellValue('AIE-A001'),
          TextCellValue('student@example.edu'),
          TextCellValue('changeme1'),
          TextCellValue('student'),
          TextCellValue('23AIEA'),
          TextCellValue('AIE-A'),
        ]);
        break;
      case AdminUserType.mentor:
        sheet.appendRow([
          TextCellValue('name'),
          TextCellValue('email'),
          TextCellValue('password'),
          TextCellValue('roles'),
          TextCellValue('classIds'),
          TextCellValue('section'),
          TextCellValue('mentorId'),
        ]);
        sheet.appendRow([
          TextCellValue('CSE-P001'),
          TextCellValue('mentor@example.edu'),
          TextCellValue('changeme1'),
          TextCellValue('mentor'),
          TextCellValue('23AIEA,23AIEB'),
          TextCellValue(''),
          TextCellValue('M-001'),
        ]);
        break;
      case AdminUserType.fa:
        sheet.appendRow([
          TextCellValue('name'),
          TextCellValue('email'),
          TextCellValue('password'),
          TextCellValue('roles'),
          TextCellValue('classIds'),
          TextCellValue('section'),
          TextCellValue('facultyId'),
        ]);
        sheet.appendRow([
          TextCellValue('Dr. Name'),
          TextCellValue('fa@example.edu'),
          TextCellValue('changeme1'),
          TextCellValue('fa'),
          TextCellValue('23AIEA'),
          TextCellValue('AIE-A'),
          TextCellValue('F-001'),
        ]);
        break;
      case AdminUserType.admin:
        sheet.appendRow([
          TextCellValue('name'),
          TextCellValue('email'),
          TextCellValue('password'),
          TextCellValue('roles'),
        ]);
        sheet.appendRow([
          TextCellValue('System Admin'),
          TextCellValue('admin@example.edu'),
          TextCellValue('changeme1'),
          TextCellValue('admin'),
        ]);
        break;
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel');
    }
    return Uint8List.fromList(encoded);
  }

  static String fileNameFor(AdminUserType type) => switch (type) {
        AdminUserType.student => 'sam_upload_student.xlsx',
        AdminUserType.mentor => 'sam_upload_mentor.xlsx',
        AdminUserType.fa => 'sam_upload_faculty_advisor.xlsx',
        AdminUserType.admin => 'sam_upload_admin.xlsx',
      };

  static Future<void> shareTemplate(AdminUserType type) async {
    final bytes = buildTemplateBytes(type);
    final name = fileNameFor(type);
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          name: name,
          mimeType:
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ),
      ],
      subject: 'SAM — $name',
    );
  }
}
