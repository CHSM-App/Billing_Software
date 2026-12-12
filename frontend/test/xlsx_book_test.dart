import 'dart:convert';

import 'package:Vittam/services/xlsx_writer.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

String _part(Archive a, String name) =>
    utf8.decode(a.files.firstWhere((f) => f.name == name).content as List<int>);

void main() {
  test('buildXlsxBook writes one worksheet per sheet, wired into the workbook', () {
    final bytes = buildXlsxBook([
      const XlsxSheet('b2b', [['GSTIN'], ['29AAGCB7383J1Z4']]),
      const XlsxSheet('hsn(b2c)', [['HSN'], ['0401']]),
    ]);
    final a = ZipDecoder().decodeBytes(bytes);

    expect(_part(a, 'xl/worksheets/sheet1.xml'), contains('29AAGCB7383J1Z4'));
    expect(_part(a, 'xl/worksheets/sheet2.xml'), contains('0401'));
    final wb = _part(a, 'xl/workbook.xml');
    expect(wb, contains('<sheet name="b2b" sheetId="1" r:id="rId1"/>'));
    expect(wb, contains('<sheet name="hsn(b2c)" sheetId="2" r:id="rId2"/>'));
    final rels = _part(a, 'xl/_rels/workbook.xml.rels');
    expect(rels, contains('Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"'));
    expect(rels, contains('Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles"'));
    expect(_part(a, '[Content_Types].xml'), contains('/xl/worksheets/sheet2.xml'));
  });

  test('buildXlsx still writes a single sheet', () {
    final a = ZipDecoder().decodeBytes(buildXlsx(sheetName: 'Items', rows: [['A'], [1]]));
    expect(a.files.where((f) => f.name.startsWith('xl/worksheets/')).length, 1);
  });
}
