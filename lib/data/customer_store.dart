import 'dart:convert';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import 'measurement.dart';
import 'tailoring_order.dart';

part 'workshop_snapshot.dart';

typedef CustomerRecord = ({
  String id,
  int number,
  String name,
  String phone,
  int revision,
});
typedef DesignTile = ({
  int id,
  String name,
  Uint8List thumbnail,
  DesignCategory category,
  bool favorite,
});

enum DesignSort { newest, name }

enum Gender { male, female }

/// Optional extras kept beside a customer record.
typedef CustomerProfile = ({Gender? gender, Uint8List? photo});

/// Gallery groups shown as chips on the home page.
enum DesignCategory { local, women, men, formal, other }

String customerCode(int number) => 'Q-${number.toString().padLeft(2, '0')}';

class CustomerStore {
  static const pageSize = 50;
  CustomerStore(this._db, this._owner) {
    if (_owner.isEmpty) throw ArgumentError('Missing account');
    _db.execute('PRAGMA foreign_keys = ON');
    _transaction(() {
      final version = _db.userVersion;
      if (version == 11) return;
      if (version == 10) {
        _createCustomerNumbers();
        return;
      }
      if (version < 0 || version > 9) {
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
      if (version < 8) {
        _db.execute(
          'CREATE INDEX customers_by_name ON customers(owner,name COLLATE NOCASE,id)',
        );
      }
      final galleryColumns = {
        for (final row in _db.select('PRAGMA table_info(gallery_designs)'))
          row['name'] as String,
      };
      if (!galleryColumns.contains('category')) {
        _db.execute(
          "ALTER TABLE gallery_designs ADD COLUMN category TEXT NOT NULL DEFAULT 'other'",
        );
      }
      if (!galleryColumns.contains('favorite')) {
        _db.execute(
          'ALTER TABLE gallery_designs ADD COLUMN favorite INTEGER NOT NULL DEFAULT 0 CHECK(favorite IN (0,1))',
        );
      }
      _db.execute('''
        CREATE TABLE IF NOT EXISTS customer_profiles (
          owner TEXT NOT NULL, id TEXT NOT NULL,
          gender TEXT CHECK(gender IN ('male','female')), photo BLOB,
          PRIMARY KEY(owner,id),
          FOREIGN KEY(owner,id) REFERENCES customers(owner,id)
        )
      ''');
      _createCustomerNumbers();
    });
  }

  void _createCustomerNumbers() {
    _db.execute(
      "CREATE TABLE customer_numbers(owner TEXT NOT NULL,id TEXT NOT NULL, number INTEGER NOT NULL CHECK(typeof(number)='integer' AND number>0), PRIMARY KEY(owner,id), UNIQUE(owner,number))",
    );
    _db.execute(
      'INSERT INTO customer_numbers SELECT owner,id,row_number() OVER (PARTITION BY owner ORDER BY rowid) FROM customers',
    );
    _db.userVersion = 11;
  }

  int get nextCustomerNumber =>
      _db.select(
            'SELECT coalesce(max(number),0)+1 AS n FROM customer_numbers WHERE owner=?',
            [_owner],
          ).single['n']
          as int;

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

  /// Saves a design and returns its id.
  int addDesign(
    String name,
    Uint8List image,
    Uint8List thumbnail, {
    DesignCategory category = DesignCategory.other,
  }) {
    if (image.isEmpty ||
        image.length > maxImageBytes ||
        thumbnail.isEmpty ||
        thumbnail.length > 512 * 1024) {
      throw const FormatException('Invalid design image or name.');
    }
    _db.execute(
      'INSERT INTO gallery_designs(owner,name,image,thumbnail,category) VALUES(?,?,?,?,?)',
      [_owner, checkedDesignName(name), image, thumbnail, category.name],
    );
    return _db.lastInsertRowId;
  }

  /// Changes a design's category and/or favorite flag.
  void updateDesign(int id, {DesignCategory? category, bool? favorite}) {
    _db.execute(
      'UPDATE gallery_designs SET category=coalesce(?,category), favorite=coalesce(?,favorite) WHERE owner=? AND id=?',
      [
        category?.name,
        favorite == null ? null : (favorite ? 1 : 0),
        _owner,
        id,
      ],
    );
    if (_db.updatedRows != 1) throw StateError('Design unavailable');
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
    DesignCategory? category,
    bool favoritesOnly = false,
  }) => _db
      .select(
        'SELECT id,name,thumbnail,category,favorite FROM gallery_designs '
        'WHERE owner=? AND instr(lower(name),lower(?))>0 '
        '${category == null ? '' : 'AND category=? '}'
        '${favoritesOnly ? 'AND favorite=1 ' : ''}'
        'ORDER BY ${sort == DesignSort.name ? "name COLLATE NOCASE, " : ""}id DESC LIMIT ? OFFSET ?',
        [
          _owner,
          query.trim(),
          if (category != null) category.name,
          designPageSize,
          offset,
        ],
      )
      .map(
        (row) => (
          id: row['id'] as int,
          name: row['name'] as String,
          thumbnail: row['thumbnail'] as Uint8List,
          category:
              DesignCategory.values.asNameMap()[row['category']] ??
              DesignCategory.other,
          favorite: row['favorite'] == 1,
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

  CustomerRecord saveRegistration({
    required String name,
    required String phone,
    CustomerRecord? original,
    required Gender? gender,
    required Uint8List? photo,
    required Map<Measurement, double> values,
    OrderDetails? order,
    TailoringOrder? originalOrder,
  }) {
    return _transaction(() {
      final record = _save(name.trim(), phone.trim(), original);
      if (values.values.any((v) => !v.isFinite || v <= 0)) {
        throw const FormatException('Invalid length');
      }
      _replaceMeasurements(record.id, values);
      saveProfile(record.id, gender: gender, photo: photo);
      if (order != null) saveOrder(record.id, order, original: originalOrder);
      if (originalOrder != null && order != null) {
        _db.execute(
          'UPDATE tailoring_orders SET measurements_cm=(SELECT json_group_object(field,cm) FROM measurements WHERE owner=? AND id=?) WHERE owner=? AND customer=? AND id=?',
          [_owner, record.id, _owner, record.id, originalOrder.id],
        );
      }
      return record;
    });
  }

  void deleteCustomer(CustomerRecord record) => _transaction(() {
    for (final table in [
      'tailoring_orders',
      'customer_profiles',
      'measurements',
      'pending_customers',
    ]) {
      final column = table == 'tailoring_orders' ? 'customer' : 'id';
      _db.execute('DELETE FROM $table WHERE owner=? AND $column=?', [
        _owner,
        record.id,
      ]);
    }
    _db.execute('DELETE FROM customers WHERE owner=? AND id=? AND revision=?', [
      _owner,
      record.id,
      record.revision,
    ]);
    if (_db.updatedRows != 1) throw StateError('Customer changed');
  });

  static CustomerRecord _record(Row row) => (
    id: row['id'] as String,
    number: row['number'] as int,
    name: row['name'] as String,
    phone: row['phone'] as String,
    revision: row['revision'] as int,
  );

  List<CustomerRecord> search({
    String query = '',
    int offset = 0,
    Gender? gender,
  }) {
    if (offset < 0) throw ArgumentError.value(offset);
    final term = query.trim();
    final idTerm = term.toLowerCase().replaceFirst(RegExp(r'^c-'), '');
    final filter = term.isEmpty
        ? ''
        : "AND (instr(lower(name), lower(?)) > 0 OR instr(phone, ?) > 0 OR instr(id, ?) > 0 OR instr(printf('q-%02d',number), lower(?)) > 0)";
    final genderFilter = gender == null
        ? ''
        : 'AND id IN (SELECT id FROM customer_profiles WHERE owner = ? AND gender = ?)';
    return _db
        .select(
          '''
      SELECT id, name, phone, revision, number FROM customers JOIN customer_numbers USING(owner,id) WHERE owner = ?
      $filter
      $genderFilter
      ORDER BY name COLLATE NOCASE, id LIMIT ? OFFSET ?
    ''',
          [
            _owner,
            if (term.isNotEmpty) ...[term, term, idTerm, term],
            if (gender != null) ...[_owner, gender.name],
            pageSize,
            offset,
          ],
        )
        .map(_record)
        .toList();
  }

  /// Number of orders saved for each of [customerIds].
  Map<String, int> orderCounts(Iterable<String> customerIds) {
    final ids = customerIds.toList();
    if (ids.isEmpty) return const {};
    return {
      for (final row in _db.select(
        'SELECT customer, count(*) AS total FROM tailoring_orders '
        'WHERE owner=? AND customer IN (${List.filled(ids.length, '?').join(',')}) '
        'GROUP BY customer',
        [_owner, ...ids],
      ))
        row['customer'] as String: row['total'] as int,
    };
  }

  static const maxPhotoBytes = 512 * 1024;

  CustomerProfile profile(String customerId) {
    final row = _db.select(
      'SELECT gender,photo FROM customer_profiles WHERE owner=? AND id=?',
      [_owner, customerId],
    ).firstOrNull;
    return (
      gender: Gender.values.asNameMap()[row?['gender']],
      photo: row?['photo'] as Uint8List?,
    );
  }

  /// Saves gender and photo; clearing both removes the profile row.
  void saveProfile(String customerId, {Gender? gender, Uint8List? photo}) {
    if (photo != null && (photo.isEmpty || photo.length > maxPhotoBytes)) {
      throw const FormatException('Invalid customer photo.');
    }
    if (gender == null && photo == null) {
      _db.execute('DELETE FROM customer_profiles WHERE owner=? AND id=?', [
        _owner,
        customerId,
      ]);
      return;
    }
    _db.execute(
      '''INSERT INTO customer_profiles(owner,id,gender,photo) VALUES(?,?,?,?)
        ON CONFLICT(owner,id) DO UPDATE SET gender=excluded.gender, photo=excluded.photo''',
      [_owner, customerId, gender?.name, photo],
    );
  }

  /// Photos for the given customers (customers without one are omitted).
  Map<String, Uint8List> customerPhotos(Iterable<String> customerIds) {
    final ids = customerIds.toList();
    if (ids.isEmpty) return const {};
    return {
      for (final row in _db.select(
        'SELECT id, photo FROM customer_profiles WHERE owner=? AND photo IS NOT NULL '
        'AND id IN (${List.filled(ids.length, '?').join(',')})',
        [_owner, ...ids],
      ))
        row['id'] as String: row['photo'] as Uint8List,
    };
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
            sandStitch: (row['pockets'] as String)
                .split(',')
                .contains('sandStitch'),
            pockets: (row['pockets'] as String)
                .split(',')
                .where((key) => key.isNotEmpty && key != 'sandStitch')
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
      [
        if (details.sandStitch) 'sandStitch',
        ...Pocket.values
            .where(details.pockets.contains)
            .map((item) => item.name),
      ].join(','),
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
      _replaceMeasurements(customer.id, values);
      return next;
    });
  }

  void _replaceMeasurements(String id, Map<Measurement, double> values) {
    _db.execute('DELETE FROM measurements WHERE owner=? AND id=?', [
      _owner,
      id,
    ]);
    for (final entry in values.entries) {
      _db.execute(
        'INSERT INTO measurements(owner,id,field,cm) VALUES(?,?,?,?)',
        [_owner, id, entry.key.name, entry.value],
      );
    }
  }

  CustomerRecord save({
    required String name,
    required String phone,
    CustomerRecord? original,
  }) {
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    return _transaction(() => _save(cleanName, cleanPhone, original));
  }

  CustomerRecord _save(
    String cleanName,
    String cleanPhone,
    CustomerRecord? original,
  ) {
    if (cleanName.isEmpty || cleanName.length > 160 || cleanPhone.length > 64) {
      throw const FormatException('Invalid customer details');
    }
    final id =
        original?.id ??
        _db.select('SELECT lower(hex(randomblob(16))) AS id').single['id']
            as String;
    final number = original?.number ?? nextCustomerNumber;
    final revision = (original?.revision ?? 0) + 1;
    if (original == null) {
      _db.execute(
        'INSERT INTO customer_numbers(owner,id,number) VALUES(?,?,?)',
        [_owner, id, number],
      );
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
    return (
      id: id,
      number: number,
      name: cleanName,
      phone: cleanPhone,
      revision: revision,
    );
  }
}
