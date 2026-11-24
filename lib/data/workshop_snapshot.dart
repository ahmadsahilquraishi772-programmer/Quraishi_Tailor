part of 'customer_store.dart';

typedef WorkshopContents = ({
  int customers,
  int measurements,
  int orders,
  int photos,
});

/// Full workshop backup: every customer, measurement, order (with its
/// measurement history) and gallery photo, plus the appearance setting.
/// Order PDFs are generated from orders, so they come back with them.
extension WorkshopSnapshot on CustomerStore {
  static const _version = 4;
  static const _tables = {
    'customer_numbers': 'id,number',
    'customers': 'id,name,phone,revision',
    'customer_profiles': 'id,gender,photo',
    'measurements': 'id,field,cm',
    'tailoring_orders': 'customer,id,revision,garment,notes,collar,sleeve,hem,pockets,pending,quantity,unit_price_afn_minor,delivery_date,measurements_cm,visit_date',
    'gallery_designs': 'id,name,thumbnail,image,category,favorite',
  };

  /// Column lists per snapshot version, so older backups still restore.
  static Map<String, String> _tablesFor(int version) => switch (version) {
    1 => {
      for (final entry in _tables.entries)
        if (entry.key != 'customer_numbers' && entry.key != 'customer_profiles')
          entry.key: entry.value,
      'gallery_designs': 'id,name,thumbnail,image',
    },
    2 => {
      for (final entry in _tables.entries)
        if (entry.key != 'customer_numbers' && entry.key != 'customer_profiles')
          entry.key: entry.value,
    },
    3 => {
      for (final entry in _tables.entries)
        if (entry.key != 'customer_numbers') entry.key: entry.value,
    },
    _ => _tables,
  };
  static const _blobColumns = {'thumbnail', 'image', 'photo'};
  static const maxBytes = 64 * 1024 * 1024;

  /// What a backup of this workshop would contain right now.
  WorkshopContents get contents {
    int count(String table, [String column = '*']) =>
        _db.select('SELECT count($column) AS total FROM $table WHERE owner=?', [
              _owner,
            ]).single['total']
            as int;
    return (
      customers: count('customers'),
      measurements: count('measurements', 'DISTINCT id'),
      orders: count('tailoring_orders'),
      photos: count('gallery_designs'),
    );
  }

  /// Reads the creation time stored at the start of a snapshot, without
  /// decoding the whole (possibly large) document.
  static DateTime? createdAt(Uint8List snapshot) {
    final head = utf8.decode(
      snapshot.sublist(0, snapshot.length < 160 ? snapshot.length : 160),
      allowMalformed: true,
    );
    final match = RegExp(r'"createdAt":"([^"]+)"').firstMatch(head);
    return match == null ? null : DateTime.tryParse(match.group(1)!)?.toLocal();
  }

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
      jsonEncode({
        // createdAt stays first so [createdAt] can read it cheaply.
        'version': _version,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'appearance': appearance,
        'tables': tables,
      }),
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
    final version = data is Map ? data['version'] : null;
    if (data is! Map ||
        (version != 1 && version != 2 && version != 3 && version != _version) ||
        data['appearance'] is! String ||
        data['tables'] is! Map) {
      throw const FormatException('Unsupported backup.');
    }
    final tables = data['tables'] as Map;
    final layout = _tablesFor(version as int);
    if (tables.length != layout.length ||
        !layout.keys.every(tables.containsKey)) {
      throw const FormatException('Incomplete backup.');
    }
    return _transaction(() {
      _db.execute('DELETE FROM pending_customers WHERE owner=?', [_owner]);
      for (final table in _tables.keys.toList().reversed) {
        _db.execute('DELETE FROM $table WHERE owner=?', [_owner]);
      }
      for (final entry in layout.entries) {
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
                if (_blobColumns.contains(columns[index]) && row[index] != null)
                  base64Decode(row[index] as String)
                else
                  row[index],
            ]);
          }
        } finally {
          insert.close();
        }
      }
      if (version < 4) {
        _db.execute(
          'INSERT INTO customer_numbers SELECT owner,id,row_number() OVER (ORDER BY rowid) FROM customers WHERE owner=?',
          [_owner],
        );
      } else if (_db.select(
        'SELECT id FROM customers WHERE owner=? EXCEPT SELECT id FROM customer_numbers WHERE owner=? LIMIT 1',
        [_owner, _owner],
      ).isNotEmpty) {
        throw const FormatException('Missing customer number.');
      }
      return data['appearance'] as String;
    });
  }
}
