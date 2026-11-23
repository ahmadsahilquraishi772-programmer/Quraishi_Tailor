import 'dart:convert';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import 'measurement.dart';
import 'tailoring_order.dart';

part 'workshop_snapshot.dart';

typedef CustomerRecord = ({String id, String name, String phone, int revision});
typedef DesignTile = ({int id, String name, Uint8List thumbnail});

enum DesignSort { newest, name }

class CustomerStore {
  static const pageSize = 50;
  CustomerStore(this._db, this._owner) {
    if (_owner.isEmpty) throw ArgumentError('Missing account');
    _db.execute('PRAGMA foreign_keys = ON');
    _transaction(() {
      final version = _db.userVersion;
      if (version == 8) return;
      if (version < 0 || version > 7) {
        throw StateError('Unsupported database version: $version');
      }
      if (version == 0) {
        _db.execute('''
        CREATE TABLE customers (
          owner TEXT NOT NULL, id TEXT NOT NULL, name TEXT NOT NULL,
          phone TEXT NOT NULL, revision INTEGER NOT NULL CHECK(revision > 0),
          PRIMARY KEY(owner, id)
        );
        CREATE TABLE pending_customers (
          owner TEXT NOT NULL, id TEXT NOT NULL, revision INTEGER NOT NULL,
          PRIMARY KEY(owner, id),
          FOREIGN KEY(owner, id) REFERENCES customers(owner, id)
        );
        PRAGMA user_version = 1;
      ''');
      }
      if (version < 2) {
        _db.execute('''
        CREATE TABLE measurements (
          owner TEXT NOT NULL, id TEXT NOT NULL, field TEXT NOT NULL,
          cm REAL NOT NULL CHECK(cm > 0), PRIMARY KEY(owner,id,field),
          FOREIGN KEY(owner,id) REFERENCES customers(owner,id)
        );
        PRAGMA user_version = 2;
      ''');
      }
      if (version < 3) {
        _db.execute('''
        CREATE TABLE tailoring_orders (
          owner TEXT NOT NULL, customer TEXT NOT NULL, id TEXT NOT NULL,
          revision INTEGER NOT NULL, garment TEXT NOT NULL, notes TEXT NOT NULL,
          collar TEXT, sleeve TEXT, hem TEXT, pockets TEXT NOT NULL,
          pending INTEGER NOT NULL CHECK(pending IN (0,1)),
          PRIMARY KEY(owner,id), FOREIGN KEY(owner,customer) REFERENCES customers(owner,id)
        );
        CREATE INDEX orders_by_customer ON tailoring_orders(owner,customer);
        PRAGMA user_version = 3;
      ''');
      }
      if (version < 4) {
        _db.execute('''
        ALTER TABLE tailoring_orders ADD COLUMN quantity INTEGER NOT NULL DEFAULT 1 CHECK(quantity BETWEEN 1 AND 9999);
        ALTER TABLE tailoring_orders ADD COLUMN unit_price_afn_minor INTEGER CHECK(unit_price_afn_minor BETWEEN 0 AND 9999999999);
        ALTER TABLE tailoring_orders ADD COLUMN delivery_date TEXT;
        PRAGMA user_version = 4;
      ''');
      }
      if (version < 5) {
        _db.execute('''
        CREATE TABLE gallery_designs (
          id INTEGER PRIMARY KEY, owner TEXT NOT NULL, name TEXT NOT NULL,
          thumbnail BLOB NOT NULL, image BLOB NOT NULL
        );
        CREATE INDEX gallery_owner ON gallery_designs(owner,id);
        PRAGMA user_version = 5;
      ''');
      }
      if (version < 6) {
        _db.execute('''
        ALTER TABLE tailoring_orders ADD COLUMN measurements_cm TEXT;
        PRAGMA user_version = 6;
      ''');
      }
      if (version < 7) {
        _db.execute('ALTER TABLE tailoring_orders ADD COLUMN visit_date TEXT');
      }
      _db.execute(
        'CREATE INDEX customers_by_name ON customers(owner,name COLLATE NOCASE,id)',
      );
      _db.userVersion = 8;
    });
  }

  final CommonDatabase _db;
  final String _owner;
  void close() => _db.close();

  static const designPageSize = 12;
  static const maxImageBytes = 8 * 1024 * 1024;
  static String checkedDesignName(String value) {
    final name = value.trim();
    if (name.isEmpty || name.length > 255) {
      throw const FormatException('Enter a name of 1–255 characters.');
    }
    return name;
  }

  void addDesign(String name, Uint8List image, Uint8List thumbnail) {
    if (image.isEmpty ||
        image.length > maxImageBytes ||
        thumbnail.isEmpty ||
        thumbnail.length > 512 * 1024) {
      throw const FormatException('Invalid design image or name.');
    }
    _db.execute(
      'INSERT INTO gallery_designs(owner,name,image,thumbnail) VALUES(?,?,?,?)',
      [_owner, checkedDesignName(name), image, thumbnail],
    );
  }

  void renameDesign(int id, String name) {
    _db.execute('UPDATE gallery_designs SET name=? WHERE owner=? AND id=?', [
      checkedDesignName(name),
      _owner,
      id,
    ]);
    if (_db.updatedRows != 1) throw StateError('Design unavailable');
  }

  void deleteDesign(int id) {
    _db.execute('DELETE FROM gallery_designs WHERE owner=? AND id=?', [
      _owner,
      id,
    ]);
    if (_db.updatedRows != 1) throw StateError('Design unavailable');
  }

  List<DesignTile> designs(
    String query,
    int offset, {
    DesignSort sort = DesignSort.newest,
  }) => _db
      .select(
        'SELECT id,name,thumbnail FROM gallery_designs WHERE owner=? AND instr(lower(name),lower(?))>0 ORDER BY ${sort == DesignSort.name ? "name COLLATE NOCASE, " : ""}id DESC LIMIT ? OFFSET ?',
        [_owner, query.trim(), designPageSize, offset],
      )
      .map(
        (row) => (
          id: row['id'] as int,
          name: row['name'] as String,
          thumbnail: row['thumbnail'] as Uint8List,
        ),
      )
      .toList();

  Uint8List? designImage(int id) =>
      _db.select('SELECT image FROM gallery_designs WHERE owner=? AND id=?', [
            _owner,
            id,
          ]).firstOrNull?['image']
          as Uint8List?;

  T _transaction<T>(T Function() operation) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final result = operation();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  static CustomerRecord _record(Row row) => (
    id: row['id'] as String,
    name: row['name'] as String,
    phone: row['phone'] as String,
    revision: row['revision'] as int,
  );

  List<CustomerRecord> search({String query = '', int offset = 0}) {
    if (offset < 0) throw ArgumentError.value(offset);
    final term = query.trim();
    final filter = term.isEmpty
        ? ''
        : 'AND (instr(lower(name), lower(?)) > 0 OR instr(phone, ?) > 0 OR instr(id, lower(?)) > 0)';
    return _db
        .select(
          '''
      SELECT id, name, phone, revision FROM customers WHERE owner = ?
      $filter
      ORDER BY name COLLATE NOCASE, id LIMIT ? OFFSET ?
    ''',
          [
            _owner,
            if (term.isNotEmpty) ...[term, term, term],
            pageSize,
            offset,
          ],
        )
        .map(_record)
        .toList();
  }

  int get pendingCount =>
      _db.select(
            'SELECT (SELECT count(*) FROM pending_customers WHERE owner=?) + (SELECT count(*) FROM tailoring_orders WHERE owner=? AND pending=1) AS total',
            [_owner, _owner],
          ).single['total']
          as int;

  List<TailoringOrder> orders(String customerId, {int offset = 0}) => _db
      .select(
        'SELECT * FROM tailoring_orders WHERE owner=? AND customer=? ORDER BY rowid DESC LIMIT ? OFFSET ?',
        [_owner, customerId, pageSize, offset],
      )
      .map(
        (row) => (
          id: row['id'] as String,
          revision: row['revision'] as int,
          measurements: row['measurements_cm'] == null
              ? null
              : Map<Measurement, double>.unmodifiable(
                  (jsonDecode(
                    row['measurements_cm'] as String,
                  ) as Map<String, dynamic>).map(
                    (key, value) => MapEntry(
                      Measurement.values.byName(key),
                      (value as num).toDouble(),
                    ),
                  ),
                ),
          details: (
            garment: row['garment'] as String,
            quantity: row['quantity'] as int,
            unitPriceMinor: row['unit_price_afn_minor'] as int?,
            deliveryDate: row['delivery_date'] as String?,
            visitDate: row['visit_date'] as String?,
            notes: row['notes'] as String,
            collar: row['collar'] == null
                ? null
                : Collar.values.byName(row['collar'] as String),
            sleeve: row['sleeve'] == null
                ? null
                : Sleeve.values.byName(row['sleeve'] as String),
            hem: row['hem'] == null
                ? null
                : Hem.values.byName(row['hem'] as String),
            pockets: (row['pockets'] as String)
                .split(',')
                .where((key) => key.isNotEmpty)
                .map(Pocket.values.byName)
                .toSet(),
          ),
        ),
      )
      .toList();

  void saveOrder(
    String customerId,
    OrderDetails details, {
    TailoringOrder? original,
  }) {
    final garment = details.garment.trim();
    if (garment.isEmpty ||
        garment.length > 120 ||
        details.notes.length > 4000) {
      throw const FormatException(
        'Enter a garment name (1–120 characters) and notes of up to 4000 characters.',
      );
    }
    OrderTerms.validate(details);
    final fields = [
      details.quantity,
      details.unitPriceMinor,
      details.deliveryDate,
      details.visitDate,
      garment,
      details.notes,
      details.collar?.name,
      details.sleeve?.name,
      details.hem?.name,
      Pocket.values
          .where(details.pockets.contains)
          .map((item) => item.name)
          .join(','),
    ];
    if (original == null) {
      _db.execute(
        '''INSERT INTO tailoring_orders(owner,customer,id,revision,pending,quantity,unit_price_afn_minor,delivery_date,visit_date,garment,notes,collar,sleeve,hem,pockets,measurements_cm)
        VALUES(?,?,lower(hex(randomblob(16))),1,1,?,?,?,?,?,?,?,?,?,?,
        (SELECT json_group_object(field,cm) FROM measurements WHERE owner=? AND id=?))''',
        [_owner, customerId, ...fields, _owner, customerId],
      );
    } else {
      _db.execute(
        '''UPDATE tailoring_orders SET quantity=?,unit_price_afn_minor=?,delivery_date=?,visit_date=?,garment=?,notes=?,collar=?,sleeve=?,hem=?,pockets=?,
        revision=revision+1,pending=1 WHERE owner=? AND customer=? AND id=? AND revision=?''',
        [...fields, _owner, customerId, original.id, original.revision],
      );
      if (_db.updatedRows != 1) {
        throw StateError('Order changed or unavailable');
      }
    }
  }

  Map<Measurement, double> measurements(String id) => {
    for (final row in _db.select(
      'SELECT field,cm FROM measurements WHERE owner=? AND id=?',
      [_owner, id],
    ))
      Measurement.values.byName(row['field'] as String): (row['cm'] as num)
          .toDouble(),
  };

  CustomerRecord saveMeasurements(
    CustomerRecord customer,
    Map<Measurement, double> values,
  ) {
    if (values.values.any((value) => !value.isFinite || value <= 0)) {
      throw const FormatException('Invalid length');
    }
    return _transaction(() {
      final next = _save(customer.name, customer.phone, customer);
      _db.execute('DELETE FROM measurements WHERE owner=? AND id=?', [
        _owner,
        customer.id,
      ]);
      for (final entry in values.entries) {
        _db.execute(
          'INSERT INTO measurements(owner,id,field,cm) VALUES(?,?,?,?)',
          [_owner, customer.id, entry.key.name, entry.value],
        );
      }
      return next;
    });
  }

  CustomerRecord save({
    required String name,
    required String phone,
    CustomerRecord? original,
  }) {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    if (cleanName.isEmpty || cleanName.length > 160 || cleanPhone.length > 64) {
      throw const FormatException('Invalid customer details');
    }
    return _transaction(() => _save(cleanName, cleanPhone, original));
  }

  CustomerRecord _save(
    String cleanName,
    String cleanPhone,
    CustomerRecord? original,
  ) {
    final id =
        original?.id ??
        _db.select('SELECT lower(hex(randomblob(16))) AS id').single['id']
            as String;
    final revision = (original?.revision ?? 0) + 1;
    if (original == null) {
      _db.execute(
        'INSERT INTO customers(owner,id,name,phone,revision) VALUES(?,?,?,?,?)',
        [_owner, id, cleanName, cleanPhone, revision],
      );
    } else {
      _db.execute(
        'UPDATE customers SET name=?,phone=?,revision=? WHERE owner=? AND id=? AND revision=?',
        [cleanName, cleanPhone, revision, _owner, id, original.revision],
      );
      if (_db.updatedRows != 1) {
        throw StateError('Customer changed or unavailable');
      }
    }
    _db.execute(
      '''INSERT INTO pending_customers(owner,id,revision) VALUES(?,?,?)
        ON CONFLICT(owner,id) DO UPDATE SET revision=excluded.revision''',
      [_owner, id, revision],
    );
    return (id: id, name: cleanName, phone: cleanPhone, revision: revision);
  }
}
