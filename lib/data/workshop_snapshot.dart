part of 'customer_store.dart';

extension WorkshopSnapshot on CustomerStore {
  static const _tables = {
    'customers': 'id,name,phone,revision',
    'measurements': 'id,field,cm',
    'tailoring_orders': 'customer,id,revision,garment,notes,collar,sleeve,hem,pockets,pending,quantity,unit_price_afn_minor,delivery_date,measurements_cm,visit_date',
    'gallery_designs': 'id,name,thumbnail,image',
  };
  static const maxBytes = 64 * 1024 * 1024;

  Uint8List snapshot(String appearance) => _transaction(() {
    final tables = <String, List<List<Object?>>>{};
    var size = 0;
    for (final entry in _tables.entries) {
      final rows = tables[entry.key] = [];
      final statement = _db.prepare(
        'SELECT ${entry.value} FROM ${entry.key} WHERE owner=?',
      );
      try {
        final cursor = statement.selectCursor([_owner]);
        while (cursor.moveNext()) {
          final row = cursor.current.values
              .map((value) => value is Uint8List ? base64Encode(value) : value)
              .toList();
          size += utf8.encode(jsonEncode(row)).length + 1;
          if (size > maxBytes) {
            throw const FormatException('Backup exceeds the 64 MiB limit.');
          }
          rows.add(row);
        }
      } finally {
        statement.close();
      }
    }
    final bytes = utf8.encode(
      jsonEncode({'version': 1, 'appearance': appearance, 'tables': tables}),
    );
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup too large.');
    }
    return bytes;
  });

  String restoreSnapshot(Uint8List bytes) {
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup too large.');
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map ||
        data['version'] != 1 ||
        data['appearance'] is! String ||
        data['tables'] is! Map) {
      throw const FormatException('Unsupported backup.');
    }
    final tables = data['tables'] as Map;
    if (tables.length != _tables.length ||
        !_tables.keys.every(tables.containsKey)) {
      throw const FormatException('Incomplete backup.');
    }
    return _transaction(() {
      _db.execute('DELETE FROM pending_customers WHERE owner=?', [_owner]);
      for (final table in _tables.keys.toList().reversed) {
        _db.execute('DELETE FROM $table WHERE owner=?', [_owner]);
      }
      for (final entry in _tables.entries) {
        final columns = entry.value.split(',');
        final rows = tables[entry.key];
        if (rows is! List) throw const FormatException('Invalid table.');
        final insert = _db.prepare(
          'INSERT INTO ${entry.key}(owner,${entry.value}) VALUES(${List.filled(columns.length + 1, '?').join(',')})',
        );
        try {
          for (final row in rows) {
            if (row is! List || row.length != columns.length) {
              throw const FormatException('Invalid record.');
            }
            insert.execute([
              _owner,
              for (var index = 0; index < columns.length; index++)
                if (entry.key == 'gallery_designs' &&
                    (columns[index] == 'image' ||
                        columns[index] == 'thumbnail'))
                  base64Decode(row[index] as String)
                else
                  row[index],
            ]);
          }
        } finally {
          insert.close();
        }
      }
      return data['appearance'] as String;
    });
  }
}
