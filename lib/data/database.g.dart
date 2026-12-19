// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $CustomersTable extends Customers
    with TableInfo<$CustomersTable, Customer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _fullNameMeta =
      const VerificationMeta('fullName');
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
      'full_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> balanceMru =
      GeneratedColumn<String>('balance_mru', aliasedName, false,
              type: DriftSqlType.string,
              requiredDuringInsert: false,
              defaultValue: const Constant('0'))
          .withConverter<Decimal>($CustomersTable.$converterbalanceMru);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, fullName, phone, balanceMru, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'customers';
  @override
  VerificationContext validateIntegrity(Insertable<Customer> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('full_name')) {
      context.handle(_fullNameMeta,
          fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta));
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Customer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Customer(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      fullName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}full_name'])!,
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone']),
      balanceMru: $CustomersTable.$converterbalanceMru.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}balance_mru'])!),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $CustomersTable createAlias(String alias) {
    return $CustomersTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converterbalanceMru =
      const DecimalConverter();
}

class Customer extends DataClass implements Insertable<Customer> {
  final String id;
  final String fullName;
  final String? phone;
  final Decimal balanceMru;
  final DateTime updatedAt;
  const Customer(
      {required this.id,
      required this.fullName,
      this.phone,
      required this.balanceMru,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['full_name'] = Variable<String>(fullName);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    {
      map['balance_mru'] = Variable<String>(
          $CustomersTable.$converterbalanceMru.toSql(balanceMru));
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CustomersCompanion toCompanion(bool nullToAbsent) {
    return CustomersCompanion(
      id: Value(id),
      fullName: Value(fullName),
      phone:
          phone == null && nullToAbsent ? const Value.absent() : Value(phone),
      balanceMru: Value(balanceMru),
      updatedAt: Value(updatedAt),
    );
  }

  factory Customer.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Customer(
      id: serializer.fromJson<String>(json['id']),
      fullName: serializer.fromJson<String>(json['fullName']),
      phone: serializer.fromJson<String?>(json['phone']),
      balanceMru: serializer.fromJson<Decimal>(json['balanceMru']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'fullName': serializer.toJson<String>(fullName),
      'phone': serializer.toJson<String?>(phone),
      'balanceMru': serializer.toJson<Decimal>(balanceMru),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Customer copyWith(
          {String? id,
          String? fullName,
          Value<String?> phone = const Value.absent(),
          Decimal? balanceMru,
          DateTime? updatedAt}) =>
      Customer(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        phone: phone.present ? phone.value : this.phone,
        balanceMru: balanceMru ?? this.balanceMru,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Customer copyWithCompanion(CustomersCompanion data) {
    return Customer(
      id: data.id.present ? data.id.value : this.id,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      phone: data.phone.present ? data.phone.value : this.phone,
      balanceMru:
          data.balanceMru.present ? data.balanceMru.value : this.balanceMru,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Customer(')
          ..write('id: $id, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('balanceMru: $balanceMru, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, fullName, phone, balanceMru, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Customer &&
          other.id == this.id &&
          other.fullName == this.fullName &&
          other.phone == this.phone &&
          other.balanceMru == this.balanceMru &&
          other.updatedAt == this.updatedAt);
}

class CustomersCompanion extends UpdateCompanion<Customer> {
  final Value<String> id;
  final Value<String> fullName;
  final Value<String?> phone;
  final Value<Decimal> balanceMru;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CustomersCompanion({
    this.id = const Value.absent(),
    this.fullName = const Value.absent(),
    this.phone = const Value.absent(),
    this.balanceMru = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomersCompanion.insert({
    required String id,
    required String fullName,
    this.phone = const Value.absent(),
    this.balanceMru = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        fullName = Value(fullName),
        updatedAt = Value(updatedAt);
  static Insertable<Customer> custom({
    Expression<String>? id,
    Expression<String>? fullName,
    Expression<String>? phone,
    Expression<String>? balanceMru,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (balanceMru != null) 'balance_mru': balanceMru,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomersCompanion copyWith(
      {Value<String>? id,
      Value<String>? fullName,
      Value<String?>? phone,
      Value<Decimal>? balanceMru,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return CustomersCompanion(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      balanceMru: balanceMru ?? this.balanceMru,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (balanceMru.present) {
      map['balance_mru'] = Variable<String>(
          $CustomersTable.$converterbalanceMru.toSql(balanceMru.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomersCompanion(')
          ..write('id: $id, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('balanceMru: $balanceMru, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GoldBatchesTable extends GoldBatches
    with TableInfo<$GoldBatchesTable, GoldBatche> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GoldBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> targetGrams =
      GeneratedColumn<String>('target_grams', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($GoldBatchesTable.$convertertargetGrams);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal?, String> salePriceMru =
      GeneratedColumn<String>('sale_price_mru', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<Decimal?>($GoldBatchesTable.$convertersalePriceMrun);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('OPEN'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, targetGrams, salePriceMru, status, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gold_batches';
  @override
  VerificationContext validateIntegrity(Insertable<GoldBatche> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GoldBatche map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GoldBatche(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      targetGrams: $GoldBatchesTable.$convertertargetGrams.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}target_grams'])!),
      salePriceMru: $GoldBatchesTable.$convertersalePriceMrun.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}sale_price_mru'])),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $GoldBatchesTable createAlias(String alias) {
    return $GoldBatchesTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $convertertargetGrams =
      const DecimalConverter();
  static TypeConverter<Decimal, String> $convertersalePriceMru =
      const DecimalConverter();
  static TypeConverter<Decimal?, String?> $convertersalePriceMrun =
      NullAwareTypeConverter.wrap($convertersalePriceMru);
}

class GoldBatche extends DataClass implements Insertable<GoldBatche> {
  final String id;
  final String name;
  final Decimal targetGrams;
  final Decimal? salePriceMru;
  final String status;
  final DateTime createdAt;
  const GoldBatche(
      {required this.id,
      required this.name,
      required this.targetGrams,
      this.salePriceMru,
      required this.status,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    {
      map['target_grams'] = Variable<String>(
          $GoldBatchesTable.$convertertargetGrams.toSql(targetGrams));
    }
    if (!nullToAbsent || salePriceMru != null) {
      map['sale_price_mru'] = Variable<String>(
          $GoldBatchesTable.$convertersalePriceMrun.toSql(salePriceMru));
    }
    map['status'] = Variable<String>(status);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  GoldBatchesCompanion toCompanion(bool nullToAbsent) {
    return GoldBatchesCompanion(
      id: Value(id),
      name: Value(name),
      targetGrams: Value(targetGrams),
      salePriceMru: salePriceMru == null && nullToAbsent
          ? const Value.absent()
          : Value(salePriceMru),
      status: Value(status),
      createdAt: Value(createdAt),
    );
  }

  factory GoldBatche.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GoldBatche(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      targetGrams: serializer.fromJson<Decimal>(json['targetGrams']),
      salePriceMru: serializer.fromJson<Decimal?>(json['salePriceMru']),
      status: serializer.fromJson<String>(json['status']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'targetGrams': serializer.toJson<Decimal>(targetGrams),
      'salePriceMru': serializer.toJson<Decimal?>(salePriceMru),
      'status': serializer.toJson<String>(status),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  GoldBatche copyWith(
          {String? id,
          String? name,
          Decimal? targetGrams,
          Value<Decimal?> salePriceMru = const Value.absent(),
          String? status,
          DateTime? createdAt}) =>
      GoldBatche(
        id: id ?? this.id,
        name: name ?? this.name,
        targetGrams: targetGrams ?? this.targetGrams,
        salePriceMru:
            salePriceMru.present ? salePriceMru.value : this.salePriceMru,
        status: status ?? this.status,
        createdAt: createdAt ?? this.createdAt,
      );
  GoldBatche copyWithCompanion(GoldBatchesCompanion data) {
    return GoldBatche(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      targetGrams:
          data.targetGrams.present ? data.targetGrams.value : this.targetGrams,
      salePriceMru: data.salePriceMru.present
          ? data.salePriceMru.value
          : this.salePriceMru,
      status: data.status.present ? data.status.value : this.status,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GoldBatche(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('targetGrams: $targetGrams, ')
          ..write('salePriceMru: $salePriceMru, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, targetGrams, salePriceMru, status, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GoldBatche &&
          other.id == this.id &&
          other.name == this.name &&
          other.targetGrams == this.targetGrams &&
          other.salePriceMru == this.salePriceMru &&
          other.status == this.status &&
          other.createdAt == this.createdAt);
}

class GoldBatchesCompanion extends UpdateCompanion<GoldBatche> {
  final Value<String> id;
  final Value<String> name;
  final Value<Decimal> targetGrams;
  final Value<Decimal?> salePriceMru;
  final Value<String> status;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const GoldBatchesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.targetGrams = const Value.absent(),
    this.salePriceMru = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GoldBatchesCompanion.insert({
    required String id,
    required String name,
    required Decimal targetGrams,
    this.salePriceMru = const Value.absent(),
    this.status = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        targetGrams = Value(targetGrams),
        createdAt = Value(createdAt);
  static Insertable<GoldBatche> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? targetGrams,
    Expression<String>? salePriceMru,
    Expression<String>? status,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (targetGrams != null) 'target_grams': targetGrams,
      if (salePriceMru != null) 'sale_price_mru': salePriceMru,
      if (status != null) 'status': status,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GoldBatchesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<Decimal>? targetGrams,
      Value<Decimal?>? salePriceMru,
      Value<String>? status,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return GoldBatchesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      targetGrams: targetGrams ?? this.targetGrams,
      salePriceMru: salePriceMru ?? this.salePriceMru,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (targetGrams.present) {
      map['target_grams'] = Variable<String>(
          $GoldBatchesTable.$convertertargetGrams.toSql(targetGrams.value));
    }
    if (salePriceMru.present) {
      map['sale_price_mru'] = Variable<String>(
          $GoldBatchesTable.$convertersalePriceMrun.toSql(salePriceMru.value));
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GoldBatchesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('targetGrams: $targetGrams, ')
          ..write('salePriceMru: $salePriceMru, ')
          ..write('status: $status, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, GoldTransaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _batchIdMeta =
      const VerificationMeta('batchId');
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
      'batch_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES gold_batches (id)'));
  static const VerificationMeta _customerIdMeta =
      const VerificationMeta('customerId');
  @override
  late final GeneratedColumn<String> customerId = GeneratedColumn<String>(
      'customer_id', aliasedName, true,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES customers (id)'));
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> weightGrams =
      GeneratedColumn<String>('weight_grams', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($TransactionsTable.$converterweightGrams);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> measuredKarat =
      GeneratedColumn<String>('measured_karat', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($TransactionsTable.$convertermeasuredKarat);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> base22Mru =
      GeneratedColumn<String>('base22_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($TransactionsTable.$converterbase22Mru);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> totalMru =
      GeneratedColumn<String>('total_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($TransactionsTable.$convertertotalMru);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('PENDING'));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        batchId,
        customerId,
        type,
        weightGrams,
        measuredKarat,
        base22Mru,
        totalMru,
        syncStatus,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(Insertable<GoldTransaction> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(_batchIdMeta,
          batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta));
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('customer_id')) {
      context.handle(
          _customerIdMeta,
          customerId.isAcceptableOrUnknown(
              data['customer_id']!, _customerIdMeta));
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GoldTransaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GoldTransaction(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      batchId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}batch_id'])!,
      customerId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_id']),
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      weightGrams: $TransactionsTable.$converterweightGrams.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}weight_grams'])!),
      measuredKarat: $TransactionsTable.$convertermeasuredKarat.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}measured_karat'])!),
      base22Mru: $TransactionsTable.$converterbase22Mru.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}base22_mru'])!),
      totalMru: $TransactionsTable.$convertertotalMru.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}total_mru'])!),
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converterweightGrams =
      const DecimalConverter();
  static TypeConverter<Decimal, String> $convertermeasuredKarat =
      const DecimalConverter();
  static TypeConverter<Decimal, String> $converterbase22Mru =
      const DecimalConverter();
  static TypeConverter<Decimal, String> $convertertotalMru =
      const DecimalConverter();
}

class GoldTransaction extends DataClass implements Insertable<GoldTransaction> {
  final String id;
  final String batchId;
  final String? customerId;
  final String type;
  final Decimal weightGrams;
  final Decimal measuredKarat;
  final Decimal base22Mru;
  final Decimal totalMru;
  final String syncStatus;
  final DateTime createdAt;
  const GoldTransaction(
      {required this.id,
      required this.batchId,
      this.customerId,
      required this.type,
      required this.weightGrams,
      required this.measuredKarat,
      required this.base22Mru,
      required this.totalMru,
      required this.syncStatus,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['batch_id'] = Variable<String>(batchId);
    if (!nullToAbsent || customerId != null) {
      map['customer_id'] = Variable<String>(customerId);
    }
    map['type'] = Variable<String>(type);
    {
      map['weight_grams'] = Variable<String>(
          $TransactionsTable.$converterweightGrams.toSql(weightGrams));
    }
    {
      map['measured_karat'] = Variable<String>(
          $TransactionsTable.$convertermeasuredKarat.toSql(measuredKarat));
    }
    {
      map['base22_mru'] = Variable<String>(
          $TransactionsTable.$converterbase22Mru.toSql(base22Mru));
    }
    {
      map['total_mru'] = Variable<String>(
          $TransactionsTable.$convertertotalMru.toSql(totalMru));
    }
    map['sync_status'] = Variable<String>(syncStatus);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      batchId: Value(batchId),
      customerId: customerId == null && nullToAbsent
          ? const Value.absent()
          : Value(customerId),
      type: Value(type),
      weightGrams: Value(weightGrams),
      measuredKarat: Value(measuredKarat),
      base22Mru: Value(base22Mru),
      totalMru: Value(totalMru),
      syncStatus: Value(syncStatus),
      createdAt: Value(createdAt),
    );
  }

  factory GoldTransaction.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GoldTransaction(
      id: serializer.fromJson<String>(json['id']),
      batchId: serializer.fromJson<String>(json['batchId']),
      customerId: serializer.fromJson<String?>(json['customerId']),
      type: serializer.fromJson<String>(json['type']),
      weightGrams: serializer.fromJson<Decimal>(json['weightGrams']),
      measuredKarat: serializer.fromJson<Decimal>(json['measuredKarat']),
      base22Mru: serializer.fromJson<Decimal>(json['base22Mru']),
      totalMru: serializer.fromJson<Decimal>(json['totalMru']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'batchId': serializer.toJson<String>(batchId),
      'customerId': serializer.toJson<String?>(customerId),
      'type': serializer.toJson<String>(type),
      'weightGrams': serializer.toJson<Decimal>(weightGrams),
      'measuredKarat': serializer.toJson<Decimal>(measuredKarat),
      'base22Mru': serializer.toJson<Decimal>(base22Mru),
      'totalMru': serializer.toJson<Decimal>(totalMru),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  GoldTransaction copyWith(
          {String? id,
          String? batchId,
          Value<String?> customerId = const Value.absent(),
          String? type,
          Decimal? weightGrams,
          Decimal? measuredKarat,
          Decimal? base22Mru,
          Decimal? totalMru,
          String? syncStatus,
          DateTime? createdAt}) =>
      GoldTransaction(
        id: id ?? this.id,
        batchId: batchId ?? this.batchId,
        customerId: customerId.present ? customerId.value : this.customerId,
        type: type ?? this.type,
        weightGrams: weightGrams ?? this.weightGrams,
        measuredKarat: measuredKarat ?? this.measuredKarat,
        base22Mru: base22Mru ?? this.base22Mru,
        totalMru: totalMru ?? this.totalMru,
        syncStatus: syncStatus ?? this.syncStatus,
        createdAt: createdAt ?? this.createdAt,
      );
  GoldTransaction copyWithCompanion(TransactionsCompanion data) {
    return GoldTransaction(
      id: data.id.present ? data.id.value : this.id,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      customerId:
          data.customerId.present ? data.customerId.value : this.customerId,
      type: data.type.present ? data.type.value : this.type,
      weightGrams:
          data.weightGrams.present ? data.weightGrams.value : this.weightGrams,
      measuredKarat: data.measuredKarat.present
          ? data.measuredKarat.value
          : this.measuredKarat,
      base22Mru: data.base22Mru.present ? data.base22Mru.value : this.base22Mru,
      totalMru: data.totalMru.present ? data.totalMru.value : this.totalMru,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GoldTransaction(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('customerId: $customerId, ')
          ..write('type: $type, ')
          ..write('weightGrams: $weightGrams, ')
          ..write('measuredKarat: $measuredKarat, ')
          ..write('base22Mru: $base22Mru, ')
          ..write('totalMru: $totalMru, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, batchId, customerId, type, weightGrams,
      measuredKarat, base22Mru, totalMru, syncStatus, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GoldTransaction &&
          other.id == this.id &&
          other.batchId == this.batchId &&
          other.customerId == this.customerId &&
          other.type == this.type &&
          other.weightGrams == this.weightGrams &&
          other.measuredKarat == this.measuredKarat &&
          other.base22Mru == this.base22Mru &&
          other.totalMru == this.totalMru &&
          other.syncStatus == this.syncStatus &&
          other.createdAt == this.createdAt);
}

class TransactionsCompanion extends UpdateCompanion<GoldTransaction> {
  final Value<String> id;
  final Value<String> batchId;
  final Value<String?> customerId;
  final Value<String> type;
  final Value<Decimal> weightGrams;
  final Value<Decimal> measuredKarat;
  final Value<Decimal> base22Mru;
  final Value<Decimal> totalMru;
  final Value<String> syncStatus;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.batchId = const Value.absent(),
    this.customerId = const Value.absent(),
    this.type = const Value.absent(),
    this.weightGrams = const Value.absent(),
    this.measuredKarat = const Value.absent(),
    this.base22Mru = const Value.absent(),
    this.totalMru = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    required String batchId,
    this.customerId = const Value.absent(),
    required String type,
    required Decimal weightGrams,
    required Decimal measuredKarat,
    required Decimal base22Mru,
    required Decimal totalMru,
    this.syncStatus = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        batchId = Value(batchId),
        type = Value(type),
        weightGrams = Value(weightGrams),
        measuredKarat = Value(measuredKarat),
        base22Mru = Value(base22Mru),
        totalMru = Value(totalMru),
        createdAt = Value(createdAt);
  static Insertable<GoldTransaction> custom({
    Expression<String>? id,
    Expression<String>? batchId,
    Expression<String>? customerId,
    Expression<String>? type,
    Expression<String>? weightGrams,
    Expression<String>? measuredKarat,
    Expression<String>? base22Mru,
    Expression<String>? totalMru,
    Expression<String>? syncStatus,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (batchId != null) 'batch_id': batchId,
      if (customerId != null) 'customer_id': customerId,
      if (type != null) 'type': type,
      if (weightGrams != null) 'weight_grams': weightGrams,
      if (measuredKarat != null) 'measured_karat': measuredKarat,
      if (base22Mru != null) 'base22_mru': base22Mru,
      if (totalMru != null) 'total_mru': totalMru,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith(
      {Value<String>? id,
      Value<String>? batchId,
      Value<String?>? customerId,
      Value<String>? type,
      Value<Decimal>? weightGrams,
      Value<Decimal>? measuredKarat,
      Value<Decimal>? base22Mru,
      Value<Decimal>? totalMru,
      Value<String>? syncStatus,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return TransactionsCompanion(
      id: id ?? this.id,
      batchId: batchId ?? this.batchId,
      customerId: customerId ?? this.customerId,
      type: type ?? this.type,
      weightGrams: weightGrams ?? this.weightGrams,
      measuredKarat: measuredKarat ?? this.measuredKarat,
      base22Mru: base22Mru ?? this.base22Mru,
      totalMru: totalMru ?? this.totalMru,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (customerId.present) {
      map['customer_id'] = Variable<String>(customerId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (weightGrams.present) {
      map['weight_grams'] = Variable<String>(
          $TransactionsTable.$converterweightGrams.toSql(weightGrams.value));
    }
    if (measuredKarat.present) {
      map['measured_karat'] = Variable<String>($TransactionsTable
          .$convertermeasuredKarat
          .toSql(measuredKarat.value));
    }
    if (base22Mru.present) {
      map['base22_mru'] = Variable<String>(
          $TransactionsTable.$converterbase22Mru.toSql(base22Mru.value));
    }
    if (totalMru.present) {
      map['total_mru'] = Variable<String>(
          $TransactionsTable.$convertertotalMru.toSql(totalMru.value));
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('customerId: $customerId, ')
          ..write('type: $type, ')
          ..write('weightGrams: $weightGrams, ')
          ..write('measuredKarat: $measuredKarat, ')
          ..write('base22Mru: $base22Mru, ')
          ..write('totalMru: $totalMru, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PaymentSplitsTable extends PaymentSplits
    with TableInfo<$PaymentSplitsTable, PaymentSplit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PaymentSplitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _transactionIdMeta =
      const VerificationMeta('transactionId');
  @override
  late final GeneratedColumn<String> transactionId = GeneratedColumn<String>(
      'transaction_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES transactions (id)'));
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
      'method', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> amountMru =
      GeneratedColumn<String>('amount_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($PaymentSplitsTable.$converteramountMru);
  static const VerificationMeta _receiptPathMeta =
      const VerificationMeta('receiptPath');
  @override
  late final GeneratedColumn<String> receiptPath = GeneratedColumn<String>(
      'receipt_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, transactionId, method, amountMru, receiptPath];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'payment_splits';
  @override
  VerificationContext validateIntegrity(Insertable<PaymentSplit> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('transaction_id')) {
      context.handle(
          _transactionIdMeta,
          transactionId.isAcceptableOrUnknown(
              data['transaction_id']!, _transactionIdMeta));
    } else if (isInserting) {
      context.missing(_transactionIdMeta);
    }
    if (data.containsKey('method')) {
      context.handle(_methodMeta,
          method.isAcceptableOrUnknown(data['method']!, _methodMeta));
    } else if (isInserting) {
      context.missing(_methodMeta);
    }
    if (data.containsKey('receipt_path')) {
      context.handle(
          _receiptPathMeta,
          receiptPath.isAcceptableOrUnknown(
              data['receipt_path']!, _receiptPathMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PaymentSplit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PaymentSplit(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      transactionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}transaction_id'])!,
      method: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}method'])!,
      amountMru: $PaymentSplitsTable.$converteramountMru.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}amount_mru'])!),
      receiptPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}receipt_path']),
    );
  }

  @override
  $PaymentSplitsTable createAlias(String alias) {
    return $PaymentSplitsTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converteramountMru =
      const DecimalConverter();
}

class PaymentSplit extends DataClass implements Insertable<PaymentSplit> {
  final String id;
  final String transactionId;
  final String method;
  final Decimal amountMru;
  final String? receiptPath;
  const PaymentSplit(
      {required this.id,
      required this.transactionId,
      required this.method,
      required this.amountMru,
      this.receiptPath});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['transaction_id'] = Variable<String>(transactionId);
    map['method'] = Variable<String>(method);
    {
      map['amount_mru'] = Variable<String>(
          $PaymentSplitsTable.$converteramountMru.toSql(amountMru));
    }
    if (!nullToAbsent || receiptPath != null) {
      map['receipt_path'] = Variable<String>(receiptPath);
    }
    return map;
  }

  PaymentSplitsCompanion toCompanion(bool nullToAbsent) {
    return PaymentSplitsCompanion(
      id: Value(id),
      transactionId: Value(transactionId),
      method: Value(method),
      amountMru: Value(amountMru),
      receiptPath: receiptPath == null && nullToAbsent
          ? const Value.absent()
          : Value(receiptPath),
    );
  }

  factory PaymentSplit.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PaymentSplit(
      id: serializer.fromJson<String>(json['id']),
      transactionId: serializer.fromJson<String>(json['transactionId']),
      method: serializer.fromJson<String>(json['method']),
      amountMru: serializer.fromJson<Decimal>(json['amountMru']),
      receiptPath: serializer.fromJson<String?>(json['receiptPath']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'transactionId': serializer.toJson<String>(transactionId),
      'method': serializer.toJson<String>(method),
      'amountMru': serializer.toJson<Decimal>(amountMru),
      'receiptPath': serializer.toJson<String?>(receiptPath),
    };
  }

  PaymentSplit copyWith(
          {String? id,
          String? transactionId,
          String? method,
          Decimal? amountMru,
          Value<String?> receiptPath = const Value.absent()}) =>
      PaymentSplit(
        id: id ?? this.id,
        transactionId: transactionId ?? this.transactionId,
        method: method ?? this.method,
        amountMru: amountMru ?? this.amountMru,
        receiptPath: receiptPath.present ? receiptPath.value : this.receiptPath,
      );
  PaymentSplit copyWithCompanion(PaymentSplitsCompanion data) {
    return PaymentSplit(
      id: data.id.present ? data.id.value : this.id,
      transactionId: data.transactionId.present
          ? data.transactionId.value
          : this.transactionId,
      method: data.method.present ? data.method.value : this.method,
      amountMru: data.amountMru.present ? data.amountMru.value : this.amountMru,
      receiptPath:
          data.receiptPath.present ? data.receiptPath.value : this.receiptPath,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PaymentSplit(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('method: $method, ')
          ..write('amountMru: $amountMru, ')
          ..write('receiptPath: $receiptPath')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, transactionId, method, amountMru, receiptPath);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PaymentSplit &&
          other.id == this.id &&
          other.transactionId == this.transactionId &&
          other.method == this.method &&
          other.amountMru == this.amountMru &&
          other.receiptPath == this.receiptPath);
}

class PaymentSplitsCompanion extends UpdateCompanion<PaymentSplit> {
  final Value<String> id;
  final Value<String> transactionId;
  final Value<String> method;
  final Value<Decimal> amountMru;
  final Value<String?> receiptPath;
  final Value<int> rowid;
  const PaymentSplitsCompanion({
    this.id = const Value.absent(),
    this.transactionId = const Value.absent(),
    this.method = const Value.absent(),
    this.amountMru = const Value.absent(),
    this.receiptPath = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PaymentSplitsCompanion.insert({
    required String id,
    required String transactionId,
    required String method,
    required Decimal amountMru,
    this.receiptPath = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        transactionId = Value(transactionId),
        method = Value(method),
        amountMru = Value(amountMru);
  static Insertable<PaymentSplit> custom({
    Expression<String>? id,
    Expression<String>? transactionId,
    Expression<String>? method,
    Expression<String>? amountMru,
    Expression<String>? receiptPath,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (transactionId != null) 'transaction_id': transactionId,
      if (method != null) 'method': method,
      if (amountMru != null) 'amount_mru': amountMru,
      if (receiptPath != null) 'receipt_path': receiptPath,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PaymentSplitsCompanion copyWith(
      {Value<String>? id,
      Value<String>? transactionId,
      Value<String>? method,
      Value<Decimal>? amountMru,
      Value<String?>? receiptPath,
      Value<int>? rowid}) {
    return PaymentSplitsCompanion(
      id: id ?? this.id,
      transactionId: transactionId ?? this.transactionId,
      method: method ?? this.method,
      amountMru: amountMru ?? this.amountMru,
      receiptPath: receiptPath ?? this.receiptPath,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (transactionId.present) {
      map['transaction_id'] = Variable<String>(transactionId.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (amountMru.present) {
      map['amount_mru'] = Variable<String>(
          $PaymentSplitsTable.$converteramountMru.toSql(amountMru.value));
    }
    if (receiptPath.present) {
      map['receipt_path'] = Variable<String>(receiptPath.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PaymentSplitsCompanion(')
          ..write('id: $id, ')
          ..write('transactionId: $transactionId, ')
          ..write('method: $method, ')
          ..write('amountMru: $amountMru, ')
          ..write('receiptPath: $receiptPath, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InvestorsTable extends Investors
    with TableInfo<$InvestorsTable, Investor> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InvestorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _fullNameMeta =
      const VerificationMeta('fullName');
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
      'full_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> balanceMru =
      GeneratedColumn<String>('balance_mru', aliasedName, false,
              type: DriftSqlType.string,
              requiredDuringInsert: false,
              defaultValue: const Constant('0'))
          .withConverter<Decimal>($InvestorsTable.$converterbalanceMru);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, fullName, phone, balanceMru, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'investors';
  @override
  VerificationContext validateIntegrity(Insertable<Investor> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('full_name')) {
      context.handle(_fullNameMeta,
          fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta));
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Investor map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Investor(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      fullName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}full_name'])!,
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone']),
      balanceMru: $InvestorsTable.$converterbalanceMru.fromSql(attachedDatabase
          .typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}balance_mru'])!),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $InvestorsTable createAlias(String alias) {
    return $InvestorsTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converterbalanceMru =
      const DecimalConverter();
}

class Investor extends DataClass implements Insertable<Investor> {
  final String id;
  final String fullName;
  final String? phone;

  /// موجب = له لدى المحل (أرسل لك مبلغاً) | سالب = عليه للمحل (أخذ أكثر مما أرسل)
  final Decimal balanceMru;
  final DateTime updatedAt;
  const Investor(
      {required this.id,
      required this.fullName,
      this.phone,
      required this.balanceMru,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['full_name'] = Variable<String>(fullName);
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    {
      map['balance_mru'] = Variable<String>(
          $InvestorsTable.$converterbalanceMru.toSql(balanceMru));
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  InvestorsCompanion toCompanion(bool nullToAbsent) {
    return InvestorsCompanion(
      id: Value(id),
      fullName: Value(fullName),
      phone:
          phone == null && nullToAbsent ? const Value.absent() : Value(phone),
      balanceMru: Value(balanceMru),
      updatedAt: Value(updatedAt),
    );
  }

  factory Investor.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Investor(
      id: serializer.fromJson<String>(json['id']),
      fullName: serializer.fromJson<String>(json['fullName']),
      phone: serializer.fromJson<String?>(json['phone']),
      balanceMru: serializer.fromJson<Decimal>(json['balanceMru']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'fullName': serializer.toJson<String>(fullName),
      'phone': serializer.toJson<String?>(phone),
      'balanceMru': serializer.toJson<Decimal>(balanceMru),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Investor copyWith(
          {String? id,
          String? fullName,
          Value<String?> phone = const Value.absent(),
          Decimal? balanceMru,
          DateTime? updatedAt}) =>
      Investor(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        phone: phone.present ? phone.value : this.phone,
        balanceMru: balanceMru ?? this.balanceMru,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Investor copyWithCompanion(InvestorsCompanion data) {
    return Investor(
      id: data.id.present ? data.id.value : this.id,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      phone: data.phone.present ? data.phone.value : this.phone,
      balanceMru:
          data.balanceMru.present ? data.balanceMru.value : this.balanceMru,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Investor(')
          ..write('id: $id, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('balanceMru: $balanceMru, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, fullName, phone, balanceMru, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Investor &&
          other.id == this.id &&
          other.fullName == this.fullName &&
          other.phone == this.phone &&
          other.balanceMru == this.balanceMru &&
          other.updatedAt == this.updatedAt);
}

class InvestorsCompanion extends UpdateCompanion<Investor> {
  final Value<String> id;
  final Value<String> fullName;
  final Value<String?> phone;
  final Value<Decimal> balanceMru;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const InvestorsCompanion({
    this.id = const Value.absent(),
    this.fullName = const Value.absent(),
    this.phone = const Value.absent(),
    this.balanceMru = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InvestorsCompanion.insert({
    required String id,
    required String fullName,
    this.phone = const Value.absent(),
    this.balanceMru = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        fullName = Value(fullName),
        updatedAt = Value(updatedAt);
  static Insertable<Investor> custom({
    Expression<String>? id,
    Expression<String>? fullName,
    Expression<String>? phone,
    Expression<String>? balanceMru,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (balanceMru != null) 'balance_mru': balanceMru,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InvestorsCompanion copyWith(
      {Value<String>? id,
      Value<String>? fullName,
      Value<String?>? phone,
      Value<Decimal>? balanceMru,
      Value<DateTime>? updatedAt,
      Value<int>? rowid}) {
    return InvestorsCompanion(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      balanceMru: balanceMru ?? this.balanceMru,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (balanceMru.present) {
      map['balance_mru'] = Variable<String>(
          $InvestorsTable.$converterbalanceMru.toSql(balanceMru.value));
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InvestorsCompanion(')
          ..write('id: $id, ')
          ..write('fullName: $fullName, ')
          ..write('phone: $phone, ')
          ..write('balanceMru: $balanceMru, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $InvestorEntriesTable extends InvestorEntries
    with TableInfo<$InvestorEntriesTable, InvestorEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $InvestorEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _investorIdMeta =
      const VerificationMeta('investorId');
  @override
  late final GeneratedColumn<String> investorId = GeneratedColumn<String>(
      'investor_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES investors (id)'));
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> amountMru =
      GeneratedColumn<String>('amount_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($InvestorEntriesTable.$converteramountMru);
  static const VerificationMeta _paymentMethodMeta =
      const VerificationMeta('paymentMethod');
  @override
  late final GeneratedColumn<String> paymentMethod = GeneratedColumn<String>(
      'payment_method', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal?, String>
      goldWeightGrams = GeneratedColumn<String>(
              'gold_weight_grams', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<Decimal?>(
              $InvestorEntriesTable.$convertergoldWeightGramsn);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal?, String> goldKarat =
      GeneratedColumn<String>('gold_karat', aliasedName, true,
              type: DriftSqlType.string, requiredDuringInsert: false)
          .withConverter<Decimal?>($InvestorEntriesTable.$convertergoldKaratn);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        investorId,
        type,
        amountMru,
        paymentMethod,
        goldWeightGrams,
        goldKarat,
        note,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'investor_entries';
  @override
  VerificationContext validateIntegrity(Insertable<InvestorEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('investor_id')) {
      context.handle(
          _investorIdMeta,
          investorId.isAcceptableOrUnknown(
              data['investor_id']!, _investorIdMeta));
    } else if (isInserting) {
      context.missing(_investorIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payment_method')) {
      context.handle(
          _paymentMethodMeta,
          paymentMethod.isAcceptableOrUnknown(
              data['payment_method']!, _paymentMethodMeta));
    } else if (isInserting) {
      context.missing(_paymentMethodMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  InvestorEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return InvestorEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      investorId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}investor_id'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      amountMru: $InvestorEntriesTable.$converteramountMru.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}amount_mru'])!),
      paymentMethod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payment_method'])!,
      goldWeightGrams: $InvestorEntriesTable.$convertergoldWeightGramsn.fromSql(
          attachedDatabase.typeMapping.read(DriftSqlType.string,
              data['${effectivePrefix}gold_weight_grams'])),
      goldKarat: $InvestorEntriesTable.$convertergoldKaratn.fromSql(
          attachedDatabase.typeMapping
              .read(DriftSqlType.string, data['${effectivePrefix}gold_karat'])),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $InvestorEntriesTable createAlias(String alias) {
    return $InvestorEntriesTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converteramountMru =
      const DecimalConverter();
  static TypeConverter<Decimal, String> $convertergoldWeightGrams =
      const DecimalConverter();
  static TypeConverter<Decimal?, String?> $convertergoldWeightGramsn =
      NullAwareTypeConverter.wrap($convertergoldWeightGrams);
  static TypeConverter<Decimal, String> $convertergoldKarat =
      const DecimalConverter();
  static TypeConverter<Decimal?, String?> $convertergoldKaratn =
      NullAwareTypeConverter.wrap($convertergoldKarat);
}

class InvestorEntry extends DataClass implements Insertable<InvestorEntry> {
  final String id;
  final String investorId;

  /// RECEIVED (أرسل لك) | PAID_CASH (أرسلت له دفعة) | PAID_GOLD (أخذ ذهباً من المخزون)
  final String type;
  final Decimal amountMru;
  final String paymentMethod;
  final Decimal? goldWeightGrams;
  final Decimal? goldKarat;
  final String? note;
  final DateTime createdAt;
  const InvestorEntry(
      {required this.id,
      required this.investorId,
      required this.type,
      required this.amountMru,
      required this.paymentMethod,
      this.goldWeightGrams,
      this.goldKarat,
      this.note,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['investor_id'] = Variable<String>(investorId);
    map['type'] = Variable<String>(type);
    {
      map['amount_mru'] = Variable<String>(
          $InvestorEntriesTable.$converteramountMru.toSql(amountMru));
    }
    map['payment_method'] = Variable<String>(paymentMethod);
    if (!nullToAbsent || goldWeightGrams != null) {
      map['gold_weight_grams'] = Variable<String>($InvestorEntriesTable
          .$convertergoldWeightGramsn
          .toSql(goldWeightGrams));
    }
    if (!nullToAbsent || goldKarat != null) {
      map['gold_karat'] = Variable<String>(
          $InvestorEntriesTable.$convertergoldKaratn.toSql(goldKarat));
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  InvestorEntriesCompanion toCompanion(bool nullToAbsent) {
    return InvestorEntriesCompanion(
      id: Value(id),
      investorId: Value(investorId),
      type: Value(type),
      amountMru: Value(amountMru),
      paymentMethod: Value(paymentMethod),
      goldWeightGrams: goldWeightGrams == null && nullToAbsent
          ? const Value.absent()
          : Value(goldWeightGrams),
      goldKarat: goldKarat == null && nullToAbsent
          ? const Value.absent()
          : Value(goldKarat),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory InvestorEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return InvestorEntry(
      id: serializer.fromJson<String>(json['id']),
      investorId: serializer.fromJson<String>(json['investorId']),
      type: serializer.fromJson<String>(json['type']),
      amountMru: serializer.fromJson<Decimal>(json['amountMru']),
      paymentMethod: serializer.fromJson<String>(json['paymentMethod']),
      goldWeightGrams: serializer.fromJson<Decimal?>(json['goldWeightGrams']),
      goldKarat: serializer.fromJson<Decimal?>(json['goldKarat']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'investorId': serializer.toJson<String>(investorId),
      'type': serializer.toJson<String>(type),
      'amountMru': serializer.toJson<Decimal>(amountMru),
      'paymentMethod': serializer.toJson<String>(paymentMethod),
      'goldWeightGrams': serializer.toJson<Decimal?>(goldWeightGrams),
      'goldKarat': serializer.toJson<Decimal?>(goldKarat),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  InvestorEntry copyWith(
          {String? id,
          String? investorId,
          String? type,
          Decimal? amountMru,
          String? paymentMethod,
          Value<Decimal?> goldWeightGrams = const Value.absent(),
          Value<Decimal?> goldKarat = const Value.absent(),
          Value<String?> note = const Value.absent(),
          DateTime? createdAt}) =>
      InvestorEntry(
        id: id ?? this.id,
        investorId: investorId ?? this.investorId,
        type: type ?? this.type,
        amountMru: amountMru ?? this.amountMru,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        goldWeightGrams: goldWeightGrams.present
            ? goldWeightGrams.value
            : this.goldWeightGrams,
        goldKarat: goldKarat.present ? goldKarat.value : this.goldKarat,
        note: note.present ? note.value : this.note,
        createdAt: createdAt ?? this.createdAt,
      );
  InvestorEntry copyWithCompanion(InvestorEntriesCompanion data) {
    return InvestorEntry(
      id: data.id.present ? data.id.value : this.id,
      investorId:
          data.investorId.present ? data.investorId.value : this.investorId,
      type: data.type.present ? data.type.value : this.type,
      amountMru: data.amountMru.present ? data.amountMru.value : this.amountMru,
      paymentMethod: data.paymentMethod.present
          ? data.paymentMethod.value
          : this.paymentMethod,
      goldWeightGrams: data.goldWeightGrams.present
          ? data.goldWeightGrams.value
          : this.goldWeightGrams,
      goldKarat: data.goldKarat.present ? data.goldKarat.value : this.goldKarat,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('InvestorEntry(')
          ..write('id: $id, ')
          ..write('investorId: $investorId, ')
          ..write('type: $type, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('goldWeightGrams: $goldWeightGrams, ')
          ..write('goldKarat: $goldKarat, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, investorId, type, amountMru,
      paymentMethod, goldWeightGrams, goldKarat, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InvestorEntry &&
          other.id == this.id &&
          other.investorId == this.investorId &&
          other.type == this.type &&
          other.amountMru == this.amountMru &&
          other.paymentMethod == this.paymentMethod &&
          other.goldWeightGrams == this.goldWeightGrams &&
          other.goldKarat == this.goldKarat &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class InvestorEntriesCompanion extends UpdateCompanion<InvestorEntry> {
  final Value<String> id;
  final Value<String> investorId;
  final Value<String> type;
  final Value<Decimal> amountMru;
  final Value<String> paymentMethod;
  final Value<Decimal?> goldWeightGrams;
  final Value<Decimal?> goldKarat;
  final Value<String?> note;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const InvestorEntriesCompanion({
    this.id = const Value.absent(),
    this.investorId = const Value.absent(),
    this.type = const Value.absent(),
    this.amountMru = const Value.absent(),
    this.paymentMethod = const Value.absent(),
    this.goldWeightGrams = const Value.absent(),
    this.goldKarat = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  InvestorEntriesCompanion.insert({
    required String id,
    required String investorId,
    required String type,
    required Decimal amountMru,
    required String paymentMethod,
    this.goldWeightGrams = const Value.absent(),
    this.goldKarat = const Value.absent(),
    this.note = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        investorId = Value(investorId),
        type = Value(type),
        amountMru = Value(amountMru),
        paymentMethod = Value(paymentMethod),
        createdAt = Value(createdAt);
  static Insertable<InvestorEntry> custom({
    Expression<String>? id,
    Expression<String>? investorId,
    Expression<String>? type,
    Expression<String>? amountMru,
    Expression<String>? paymentMethod,
    Expression<String>? goldWeightGrams,
    Expression<String>? goldKarat,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (investorId != null) 'investor_id': investorId,
      if (type != null) 'type': type,
      if (amountMru != null) 'amount_mru': amountMru,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      if (goldWeightGrams != null) 'gold_weight_grams': goldWeightGrams,
      if (goldKarat != null) 'gold_karat': goldKarat,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  InvestorEntriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? investorId,
      Value<String>? type,
      Value<Decimal>? amountMru,
      Value<String>? paymentMethod,
      Value<Decimal?>? goldWeightGrams,
      Value<Decimal?>? goldKarat,
      Value<String?>? note,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return InvestorEntriesCompanion(
      id: id ?? this.id,
      investorId: investorId ?? this.investorId,
      type: type ?? this.type,
      amountMru: amountMru ?? this.amountMru,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      goldWeightGrams: goldWeightGrams ?? this.goldWeightGrams,
      goldKarat: goldKarat ?? this.goldKarat,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (investorId.present) {
      map['investor_id'] = Variable<String>(investorId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (amountMru.present) {
      map['amount_mru'] = Variable<String>(
          $InvestorEntriesTable.$converteramountMru.toSql(amountMru.value));
    }
    if (paymentMethod.present) {
      map['payment_method'] = Variable<String>(paymentMethod.value);
    }
    if (goldWeightGrams.present) {
      map['gold_weight_grams'] = Variable<String>($InvestorEntriesTable
          .$convertergoldWeightGramsn
          .toSql(goldWeightGrams.value));
    }
    if (goldKarat.present) {
      map['gold_karat'] = Variable<String>(
          $InvestorEntriesTable.$convertergoldKaratn.toSql(goldKarat.value));
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('InvestorEntriesCompanion(')
          ..write('id: $id, ')
          ..write('investorId: $investorId, ')
          ..write('type: $type, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('goldWeightGrams: $goldWeightGrams, ')
          ..write('goldKarat: $goldKarat, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CustomerSettlementsTable extends CustomerSettlements
    with TableInfo<$CustomerSettlementsTable, CustomerSettlement> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomerSettlementsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _customerIdMeta =
      const VerificationMeta('customerId');
  @override
  late final GeneratedColumn<String> customerId = GeneratedColumn<String>(
      'customer_id', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES customers (id)'));
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
      'kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> amountMru =
      GeneratedColumn<String>('amount_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>(
              $CustomerSettlementsTable.$converteramountMru);
  static const VerificationMeta _paymentMethodMeta =
      const VerificationMeta('paymentMethod');
  @override
  late final GeneratedColumn<String> paymentMethod = GeneratedColumn<String>(
      'payment_method', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _receiptPathMeta =
      const VerificationMeta('receiptPath');
  @override
  late final GeneratedColumn<String> receiptPath = GeneratedColumn<String>(
      'receipt_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        customerId,
        kind,
        amountMru,
        paymentMethod,
        receiptPath,
        note,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'customer_settlements';
  @override
  VerificationContext validateIntegrity(Insertable<CustomerSettlement> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('customer_id')) {
      context.handle(
          _customerIdMeta,
          customerId.isAcceptableOrUnknown(
              data['customer_id']!, _customerIdMeta));
    } else if (isInserting) {
      context.missing(_customerIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
          _kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payment_method')) {
      context.handle(
          _paymentMethodMeta,
          paymentMethod.isAcceptableOrUnknown(
              data['payment_method']!, _paymentMethodMeta));
    } else if (isInserting) {
      context.missing(_paymentMethodMeta);
    }
    if (data.containsKey('receipt_path')) {
      context.handle(
          _receiptPathMeta,
          receiptPath.isAcceptableOrUnknown(
              data['receipt_path']!, _receiptPathMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomerSettlement map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomerSettlement(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      customerId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer_id'])!,
      kind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      amountMru: $CustomerSettlementsTable.$converteramountMru.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}amount_mru'])!),
      paymentMethod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payment_method'])!,
      receiptPath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}receipt_path']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $CustomerSettlementsTable createAlias(String alias) {
    return $CustomerSettlementsTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converteramountMru =
      const DecimalConverter();
}

class CustomerSettlement extends DataClass
    implements Insertable<CustomerSettlement> {
  final String id;
  final String customerId;

  /// PAY_TO_CUSTOMER (+balance) | ADD_SHOP_DEBT (-balance) | RECEIVE_FROM_CUSTOMER (-balance) | ADD_CLIENT_DEBT (+balance)
  final String kind;
  final Decimal amountMru;
  final String paymentMethod;
  final String? receiptPath;
  final String? note;
  final DateTime createdAt;
  const CustomerSettlement(
      {required this.id,
      required this.customerId,
      required this.kind,
      required this.amountMru,
      required this.paymentMethod,
      this.receiptPath,
      this.note,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['customer_id'] = Variable<String>(customerId);
    map['kind'] = Variable<String>(kind);
    {
      map['amount_mru'] = Variable<String>(
          $CustomerSettlementsTable.$converteramountMru.toSql(amountMru));
    }
    map['payment_method'] = Variable<String>(paymentMethod);
    if (!nullToAbsent || receiptPath != null) {
      map['receipt_path'] = Variable<String>(receiptPath);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CustomerSettlementsCompanion toCompanion(bool nullToAbsent) {
    return CustomerSettlementsCompanion(
      id: Value(id),
      customerId: Value(customerId),
      kind: Value(kind),
      amountMru: Value(amountMru),
      paymentMethod: Value(paymentMethod),
      receiptPath: receiptPath == null && nullToAbsent
          ? const Value.absent()
          : Value(receiptPath),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory CustomerSettlement.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomerSettlement(
      id: serializer.fromJson<String>(json['id']),
      customerId: serializer.fromJson<String>(json['customerId']),
      kind: serializer.fromJson<String>(json['kind']),
      amountMru: serializer.fromJson<Decimal>(json['amountMru']),
      paymentMethod: serializer.fromJson<String>(json['paymentMethod']),
      receiptPath: serializer.fromJson<String?>(json['receiptPath']),
      note: serializer.fromJson<String?>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'customerId': serializer.toJson<String>(customerId),
      'kind': serializer.toJson<String>(kind),
      'amountMru': serializer.toJson<Decimal>(amountMru),
      'paymentMethod': serializer.toJson<String>(paymentMethod),
      'receiptPath': serializer.toJson<String?>(receiptPath),
      'note': serializer.toJson<String?>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CustomerSettlement copyWith(
          {String? id,
          String? customerId,
          String? kind,
          Decimal? amountMru,
          String? paymentMethod,
          Value<String?> receiptPath = const Value.absent(),
          Value<String?> note = const Value.absent(),
          DateTime? createdAt}) =>
      CustomerSettlement(
        id: id ?? this.id,
        customerId: customerId ?? this.customerId,
        kind: kind ?? this.kind,
        amountMru: amountMru ?? this.amountMru,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        receiptPath: receiptPath.present ? receiptPath.value : this.receiptPath,
        note: note.present ? note.value : this.note,
        createdAt: createdAt ?? this.createdAt,
      );
  CustomerSettlement copyWithCompanion(CustomerSettlementsCompanion data) {
    return CustomerSettlement(
      id: data.id.present ? data.id.value : this.id,
      customerId:
          data.customerId.present ? data.customerId.value : this.customerId,
      kind: data.kind.present ? data.kind.value : this.kind,
      amountMru: data.amountMru.present ? data.amountMru.value : this.amountMru,
      paymentMethod: data.paymentMethod.present
          ? data.paymentMethod.value
          : this.paymentMethod,
      receiptPath:
          data.receiptPath.present ? data.receiptPath.value : this.receiptPath,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomerSettlement(')
          ..write('id: $id, ')
          ..write('customerId: $customerId, ')
          ..write('kind: $kind, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('receiptPath: $receiptPath, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, customerId, kind, amountMru,
      paymentMethod, receiptPath, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomerSettlement &&
          other.id == this.id &&
          other.customerId == this.customerId &&
          other.kind == this.kind &&
          other.amountMru == this.amountMru &&
          other.paymentMethod == this.paymentMethod &&
          other.receiptPath == this.receiptPath &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class CustomerSettlementsCompanion extends UpdateCompanion<CustomerSettlement> {
  final Value<String> id;
  final Value<String> customerId;
  final Value<String> kind;
  final Value<Decimal> amountMru;
  final Value<String> paymentMethod;
  final Value<String?> receiptPath;
  final Value<String?> note;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CustomerSettlementsCompanion({
    this.id = const Value.absent(),
    this.customerId = const Value.absent(),
    this.kind = const Value.absent(),
    this.amountMru = const Value.absent(),
    this.paymentMethod = const Value.absent(),
    this.receiptPath = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomerSettlementsCompanion.insert({
    required String id,
    required String customerId,
    required String kind,
    required Decimal amountMru,
    required String paymentMethod,
    this.receiptPath = const Value.absent(),
    this.note = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        customerId = Value(customerId),
        kind = Value(kind),
        amountMru = Value(amountMru),
        paymentMethod = Value(paymentMethod),
        createdAt = Value(createdAt);
  static Insertable<CustomerSettlement> custom({
    Expression<String>? id,
    Expression<String>? customerId,
    Expression<String>? kind,
    Expression<String>? amountMru,
    Expression<String>? paymentMethod,
    Expression<String>? receiptPath,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (customerId != null) 'customer_id': customerId,
      if (kind != null) 'kind': kind,
      if (amountMru != null) 'amount_mru': amountMru,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      if (receiptPath != null) 'receipt_path': receiptPath,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomerSettlementsCompanion copyWith(
      {Value<String>? id,
      Value<String>? customerId,
      Value<String>? kind,
      Value<Decimal>? amountMru,
      Value<String>? paymentMethod,
      Value<String?>? receiptPath,
      Value<String?>? note,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return CustomerSettlementsCompanion(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      kind: kind ?? this.kind,
      amountMru: amountMru ?? this.amountMru,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      receiptPath: receiptPath ?? this.receiptPath,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (customerId.present) {
      map['customer_id'] = Variable<String>(customerId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (amountMru.present) {
      map['amount_mru'] = Variable<String>(
          $CustomerSettlementsTable.$converteramountMru.toSql(amountMru.value));
    }
    if (paymentMethod.present) {
      map['payment_method'] = Variable<String>(paymentMethod.value);
    }
    if (receiptPath.present) {
      map['receipt_path'] = Variable<String>(receiptPath.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomerSettlementsCompanion(')
          ..write('id: $id, ')
          ..write('customerId: $customerId, ')
          ..write('kind: $kind, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('receiptPath: $receiptPath, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CashboxEntriesTable extends CashboxEntries
    with TableInfo<$CashboxEntriesTable, CashboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CashboxEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  late final GeneratedColumnWithTypeConverter<Decimal, String> amountMru =
      GeneratedColumn<String>('amount_mru', aliasedName, false,
              type: DriftSqlType.string, requiredDuringInsert: true)
          .withConverter<Decimal>($CashboxEntriesTable.$converteramountMru);
  static const VerificationMeta _paymentMethodMeta =
      const VerificationMeta('paymentMethod');
  @override
  late final GeneratedColumn<String> paymentMethod = GeneratedColumn<String>(
      'payment_method', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('CASH'));
  static const VerificationMeta _categoryMeta =
      const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
      'category', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _referenceTxIdMeta =
      const VerificationMeta('referenceTxId');
  @override
  late final GeneratedColumn<String> referenceTxId = GeneratedColumn<String>(
      'reference_tx_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        type,
        amountMru,
        paymentMethod,
        category,
        note,
        referenceTxId,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cashbox_entries';
  @override
  VerificationContext validateIntegrity(Insertable<CashboxEntry> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payment_method')) {
      context.handle(
          _paymentMethodMeta,
          paymentMethod.isAcceptableOrUnknown(
              data['payment_method']!, _paymentMethodMeta));
    }
    if (data.containsKey('category')) {
      context.handle(_categoryMeta,
          category.isAcceptableOrUnknown(data['category']!, _categoryMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('reference_tx_id')) {
      context.handle(
          _referenceTxIdMeta,
          referenceTxId.isAcceptableOrUnknown(
              data['reference_tx_id']!, _referenceTxIdMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CashboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CashboxEntry(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      amountMru: $CashboxEntriesTable.$converteramountMru.fromSql(
          attachedDatabase.typeMapping.read(
              DriftSqlType.string, data['${effectivePrefix}amount_mru'])!),
      paymentMethod: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payment_method'])!,
      category: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category']),
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note']),
      referenceTxId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reference_tx_id']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $CashboxEntriesTable createAlias(String alias) {
    return $CashboxEntriesTable(attachedDatabase, alias);
  }

  static TypeConverter<Decimal, String> $converteramountMru =
      const DecimalConverter();
}

class CashboxEntry extends DataClass implements Insertable<CashboxEntry> {
  final String id;

  /// CAPITAL_IN (+رأس مال) | CAPITAL_OUT (-سحب) | GOLD_BUY (-شراء ذهب) | GOLD_SELL (+بيع سبيكة) | EXPENSE (-مصروف) | DEBT_REPAY_OUT (-سداد دين) | DEBT_REPAY_IN (+تحصيل دين)
  final String type;
  final Decimal amountMru;
  final String paymentMethod;
  final String? category;
  final String? note;
  final String? referenceTxId;
  final DateTime createdAt;
  const CashboxEntry(
      {required this.id,
      required this.type,
      required this.amountMru,
      required this.paymentMethod,
      this.category,
      this.note,
      this.referenceTxId,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    {
      map['amount_mru'] = Variable<String>(
          $CashboxEntriesTable.$converteramountMru.toSql(amountMru));
    }
    map['payment_method'] = Variable<String>(paymentMethod);
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || referenceTxId != null) {
      map['reference_tx_id'] = Variable<String>(referenceTxId);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  CashboxEntriesCompanion toCompanion(bool nullToAbsent) {
    return CashboxEntriesCompanion(
      id: Value(id),
      type: Value(type),
      amountMru: Value(amountMru),
      paymentMethod: Value(paymentMethod),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      referenceTxId: referenceTxId == null && nullToAbsent
          ? const Value.absent()
          : Value(referenceTxId),
      createdAt: Value(createdAt),
    );
  }

  factory CashboxEntry.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CashboxEntry(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      amountMru: serializer.fromJson<Decimal>(json['amountMru']),
      paymentMethod: serializer.fromJson<String>(json['paymentMethod']),
      category: serializer.fromJson<String?>(json['category']),
      note: serializer.fromJson<String?>(json['note']),
      referenceTxId: serializer.fromJson<String?>(json['referenceTxId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'amountMru': serializer.toJson<Decimal>(amountMru),
      'paymentMethod': serializer.toJson<String>(paymentMethod),
      'category': serializer.toJson<String?>(category),
      'note': serializer.toJson<String?>(note),
      'referenceTxId': serializer.toJson<String?>(referenceTxId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  CashboxEntry copyWith(
          {String? id,
          String? type,
          Decimal? amountMru,
          String? paymentMethod,
          Value<String?> category = const Value.absent(),
          Value<String?> note = const Value.absent(),
          Value<String?> referenceTxId = const Value.absent(),
          DateTime? createdAt}) =>
      CashboxEntry(
        id: id ?? this.id,
        type: type ?? this.type,
        amountMru: amountMru ?? this.amountMru,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        category: category.present ? category.value : this.category,
        note: note.present ? note.value : this.note,
        referenceTxId:
            referenceTxId.present ? referenceTxId.value : this.referenceTxId,
        createdAt: createdAt ?? this.createdAt,
      );
  CashboxEntry copyWithCompanion(CashboxEntriesCompanion data) {
    return CashboxEntry(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      amountMru: data.amountMru.present ? data.amountMru.value : this.amountMru,
      paymentMethod: data.paymentMethod.present
          ? data.paymentMethod.value
          : this.paymentMethod,
      category: data.category.present ? data.category.value : this.category,
      note: data.note.present ? data.note.value : this.note,
      referenceTxId: data.referenceTxId.present
          ? data.referenceTxId.value
          : this.referenceTxId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CashboxEntry(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('referenceTxId: $referenceTxId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, type, amountMru, paymentMethod, category,
      note, referenceTxId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CashboxEntry &&
          other.id == this.id &&
          other.type == this.type &&
          other.amountMru == this.amountMru &&
          other.paymentMethod == this.paymentMethod &&
          other.category == this.category &&
          other.note == this.note &&
          other.referenceTxId == this.referenceTxId &&
          other.createdAt == this.createdAt);
}

class CashboxEntriesCompanion extends UpdateCompanion<CashboxEntry> {
  final Value<String> id;
  final Value<String> type;
  final Value<Decimal> amountMru;
  final Value<String> paymentMethod;
  final Value<String?> category;
  final Value<String?> note;
  final Value<String?> referenceTxId;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const CashboxEntriesCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.amountMru = const Value.absent(),
    this.paymentMethod = const Value.absent(),
    this.category = const Value.absent(),
    this.note = const Value.absent(),
    this.referenceTxId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CashboxEntriesCompanion.insert({
    required String id,
    required String type,
    required Decimal amountMru,
    this.paymentMethod = const Value.absent(),
    this.category = const Value.absent(),
    this.note = const Value.absent(),
    this.referenceTxId = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        type = Value(type),
        amountMru = Value(amountMru),
        createdAt = Value(createdAt);
  static Insertable<CashboxEntry> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<String>? amountMru,
    Expression<String>? paymentMethod,
    Expression<String>? category,
    Expression<String>? note,
    Expression<String>? referenceTxId,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (amountMru != null) 'amount_mru': amountMru,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      if (category != null) 'category': category,
      if (note != null) 'note': note,
      if (referenceTxId != null) 'reference_tx_id': referenceTxId,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CashboxEntriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? type,
      Value<Decimal>? amountMru,
      Value<String>? paymentMethod,
      Value<String?>? category,
      Value<String?>? note,
      Value<String?>? referenceTxId,
      Value<DateTime>? createdAt,
      Value<int>? rowid}) {
    return CashboxEntriesCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      amountMru: amountMru ?? this.amountMru,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      category: category ?? this.category,
      note: note ?? this.note,
      referenceTxId: referenceTxId ?? this.referenceTxId,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (amountMru.present) {
      map['amount_mru'] = Variable<String>(
          $CashboxEntriesTable.$converteramountMru.toSql(amountMru.value));
    }
    if (paymentMethod.present) {
      map['payment_method'] = Variable<String>(paymentMethod.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (referenceTxId.present) {
      map['reference_tx_id'] = Variable<String>(referenceTxId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CashboxEntriesCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('amountMru: $amountMru, ')
          ..write('paymentMethod: $paymentMethod, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('referenceTxId: $referenceTxId, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CustomersTable customers = $CustomersTable(this);
  late final $GoldBatchesTable goldBatches = $GoldBatchesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $PaymentSplitsTable paymentSplits = $PaymentSplitsTable(this);
  late final $InvestorsTable investors = $InvestorsTable(this);
  late final $InvestorEntriesTable investorEntries =
      $InvestorEntriesTable(this);
  late final $CustomerSettlementsTable customerSettlements =
      $CustomerSettlementsTable(this);
  late final $CashboxEntriesTable cashboxEntries = $CashboxEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        customers,
        goldBatches,
        transactions,
        paymentSplits,
        investors,
        investorEntries,
        customerSettlements,
        cashboxEntries
      ];
}

typedef $$CustomersTableCreateCompanionBuilder = CustomersCompanion Function({
  required String id,
  required String fullName,
  Value<String?> phone,
  Value<Decimal> balanceMru,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$CustomersTableUpdateCompanionBuilder = CustomersCompanion Function({
  Value<String> id,
  Value<String> fullName,
  Value<String?> phone,
  Value<Decimal> balanceMru,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$CustomersTableReferences
    extends BaseReferences<_$AppDatabase, $CustomersTable, Customer> {
  $$CustomersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<GoldTransaction>>
      _transactionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.transactions,
              aliasName: 'customers__id__transactions__customer_id');

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager($_db, $_db.transactions)
        .filter((f) => f.customerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$CustomerSettlementsTable,
      List<CustomerSettlement>> _customerSettlementsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.customerSettlements,
          aliasName: 'customers__id__customer_settlements__customer_id');

  $$CustomerSettlementsTableProcessedTableManager get customerSettlementsRefs {
    final manager = $$CustomerSettlementsTableTableManager(
            $_db, $_db.customerSettlements)
        .filter((f) => f.customerId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_customerSettlementsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$CustomersTableFilterComposer
    extends Composer<_$AppDatabase, $CustomersTable> {
  $$CustomersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get balanceMru =>
      $composableBuilder(
          column: $table.balanceMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> transactionsRefs(
      Expression<bool> Function($$TransactionsTableFilterComposer f) f) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.customerId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableFilterComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> customerSettlementsRefs(
      Expression<bool> Function($$CustomerSettlementsTableFilterComposer f) f) {
    final $$CustomerSettlementsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.customerSettlements,
        getReferencedColumn: (t) => t.customerId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomerSettlementsTableFilterComposer(
              $db: $db,
              $table: $db.customerSettlements,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$CustomersTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomersTable> {
  $$CustomersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get balanceMru => $composableBuilder(
      column: $table.balanceMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$CustomersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomersTable> {
  $$CustomersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get balanceMru =>
      $composableBuilder(
          column: $table.balanceMru, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> transactionsRefs<T extends Object>(
      Expression<T> Function($$TransactionsTableAnnotationComposer a) f) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.customerId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableAnnotationComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> customerSettlementsRefs<T extends Object>(
      Expression<T> Function($$CustomerSettlementsTableAnnotationComposer a)
          f) {
    final $$CustomerSettlementsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.customerSettlements,
            getReferencedColumn: (t) => t.customerId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$CustomerSettlementsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.customerSettlements,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$CustomersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CustomersTable,
    Customer,
    $$CustomersTableFilterComposer,
    $$CustomersTableOrderingComposer,
    $$CustomersTableAnnotationComposer,
    $$CustomersTableCreateCompanionBuilder,
    $$CustomersTableUpdateCompanionBuilder,
    (Customer, $$CustomersTableReferences),
    Customer,
    PrefetchHooks Function(
        {bool transactionsRefs, bool customerSettlementsRefs})> {
  $$CustomersTableTableManager(_$AppDatabase db, $CustomersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> fullName = const Value.absent(),
            Value<String?> phone = const Value.absent(),
            Value<Decimal> balanceMru = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomersCompanion(
            id: id,
            fullName: fullName,
            phone: phone,
            balanceMru: balanceMru,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String fullName,
            Value<String?> phone = const Value.absent(),
            Value<Decimal> balanceMru = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomersCompanion.insert(
            id: id,
            fullName: fullName,
            phone: phone,
            balanceMru: balanceMru,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CustomersTable, Customer>(table),
                    $$CustomersTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {transactionsRefs = false, customerSettlementsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (transactionsRefs) db.transactions,
                if (customerSettlementsRefs) db.customerSettlements
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (transactionsRefs)
                    await $_getPrefetchedDataByColumns<
                            Customer,
                            $CustomersTable,
                            GoldTransaction,
                            $TransactionsTable>(
                        currentTable: table,
                        referencedTable: $$CustomersTableReferences
                            ._transactionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$CustomersTableReferences(db, table, p0)
                                .transactionsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'customer_id',
                        typedResults: items),
                  if (customerSettlementsRefs)
                    await $_getPrefetchedDataByColumns<
                            Customer,
                            $CustomersTable,
                            CustomerSettlement,
                            $CustomerSettlementsTable>(
                        currentTable: table,
                        referencedTable: $$CustomersTableReferences
                            ._customerSettlementsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$CustomersTableReferences(db, table, p0)
                                .customerSettlementsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'customer_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$CustomersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CustomersTable,
    Customer,
    $$CustomersTableFilterComposer,
    $$CustomersTableOrderingComposer,
    $$CustomersTableAnnotationComposer,
    $$CustomersTableCreateCompanionBuilder,
    $$CustomersTableUpdateCompanionBuilder,
    (Customer, $$CustomersTableReferences),
    Customer,
    PrefetchHooks Function(
        {bool transactionsRefs, bool customerSettlementsRefs})>;
typedef $$GoldBatchesTableCreateCompanionBuilder = GoldBatchesCompanion
    Function({
  required String id,
  required String name,
  required Decimal targetGrams,
  Value<Decimal?> salePriceMru,
  Value<String> status,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$GoldBatchesTableUpdateCompanionBuilder = GoldBatchesCompanion
    Function({
  Value<String> id,
  Value<String> name,
  Value<Decimal> targetGrams,
  Value<Decimal?> salePriceMru,
  Value<String> status,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$GoldBatchesTableReferences
    extends BaseReferences<_$AppDatabase, $GoldBatchesTable, GoldBatche> {
  $$GoldBatchesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<GoldTransaction>>
      _transactionsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.transactions,
              aliasName: 'gold_batches__id__transactions__batch_id');

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager($_db, $_db.transactions)
        .filter((f) => f.batchId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$GoldBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $GoldBatchesTable> {
  $$GoldBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get targetGrams =>
      $composableBuilder(
          column: $table.targetGrams,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<Decimal?, Decimal, String> get salePriceMru =>
      $composableBuilder(
          column: $table.salePriceMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  Expression<bool> transactionsRefs(
      Expression<bool> Function($$TransactionsTableFilterComposer f) f) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.batchId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableFilterComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$GoldBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $GoldBatchesTable> {
  $$GoldBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetGrams => $composableBuilder(
      column: $table.targetGrams, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get salePriceMru => $composableBuilder(
      column: $table.salePriceMru,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$GoldBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $GoldBatchesTable> {
  $$GoldBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get targetGrams =>
      $composableBuilder(
          column: $table.targetGrams, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal?, String> get salePriceMru =>
      $composableBuilder(
          column: $table.salePriceMru, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> transactionsRefs<T extends Object>(
      Expression<T> Function($$TransactionsTableAnnotationComposer a) f) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.batchId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableAnnotationComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$GoldBatchesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GoldBatchesTable,
    GoldBatche,
    $$GoldBatchesTableFilterComposer,
    $$GoldBatchesTableOrderingComposer,
    $$GoldBatchesTableAnnotationComposer,
    $$GoldBatchesTableCreateCompanionBuilder,
    $$GoldBatchesTableUpdateCompanionBuilder,
    (GoldBatche, $$GoldBatchesTableReferences),
    GoldBatche,
    PrefetchHooks Function({bool transactionsRefs})> {
  $$GoldBatchesTableTableManager(_$AppDatabase db, $GoldBatchesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GoldBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GoldBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GoldBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<Decimal> targetGrams = const Value.absent(),
            Value<Decimal?> salePriceMru = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              GoldBatchesCompanion(
            id: id,
            name: name,
            targetGrams: targetGrams,
            salePriceMru: salePriceMru,
            status: status,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required Decimal targetGrams,
            Value<Decimal?> salePriceMru = const Value.absent(),
            Value<String> status = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              GoldBatchesCompanion.insert(
            id: id,
            name: name,
            targetGrams: targetGrams,
            salePriceMru: salePriceMru,
            status: status,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$GoldBatchesTable, GoldBatche>(table),
                    $$GoldBatchesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({transactionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (transactionsRefs) db.transactions],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (transactionsRefs)
                    await $_getPrefetchedDataByColumns<
                            GoldBatche,
                            $GoldBatchesTable,
                            GoldTransaction,
                            $TransactionsTable>(
                        currentTable: table,
                        referencedTable: $$GoldBatchesTableReferences
                            ._transactionsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$GoldBatchesTableReferences(db, table, p0)
                                .transactionsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'batch_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$GoldBatchesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GoldBatchesTable,
    GoldBatche,
    $$GoldBatchesTableFilterComposer,
    $$GoldBatchesTableOrderingComposer,
    $$GoldBatchesTableAnnotationComposer,
    $$GoldBatchesTableCreateCompanionBuilder,
    $$GoldBatchesTableUpdateCompanionBuilder,
    (GoldBatche, $$GoldBatchesTableReferences),
    GoldBatche,
    PrefetchHooks Function({bool transactionsRefs})>;
typedef $$TransactionsTableCreateCompanionBuilder = TransactionsCompanion
    Function({
  required String id,
  required String batchId,
  Value<String?> customerId,
  required String type,
  required Decimal weightGrams,
  required Decimal measuredKarat,
  required Decimal base22Mru,
  required Decimal totalMru,
  Value<String> syncStatus,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$TransactionsTableUpdateCompanionBuilder = TransactionsCompanion
    Function({
  Value<String> id,
  Value<String> batchId,
  Value<String?> customerId,
  Value<String> type,
  Value<Decimal> weightGrams,
  Value<Decimal> measuredKarat,
  Value<Decimal> base22Mru,
  Value<Decimal> totalMru,
  Value<String> syncStatus,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$TransactionsTableReferences
    extends BaseReferences<_$AppDatabase, $TransactionsTable, GoldTransaction> {
  $$TransactionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $GoldBatchesTable _batchIdTable(_$AppDatabase db) =>
      db.goldBatches.createAlias('transactions__batch_id__gold_batches__id');

  $$GoldBatchesTableProcessedTableManager get batchId {
    final $_column = $_itemColumn<String>('batch_id')!;

    final manager = $$GoldBatchesTableTableManager($_db, $_db.goldBatches)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_batchIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $CustomersTable _customerIdTable(_$AppDatabase db) =>
      db.customers.createAlias('transactions__customer_id__customers__id');

  $$CustomersTableProcessedTableManager? get customerId {
    final $_column = $_itemColumn<String>('customer_id');
    if ($_column == null) return null;
    final manager = $$CustomersTableTableManager($_db, $_db.customers)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_customerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$PaymentSplitsTable, List<PaymentSplit>>
      _paymentSplitsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.paymentSplits,
              aliasName: 'transactions__id__payment_splits__transaction_id');

  $$PaymentSplitsTableProcessedTableManager get paymentSplitsRefs {
    final manager = $$PaymentSplitsTableTableManager($_db, $_db.paymentSplits)
        .filter(
            (f) => f.transactionId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_paymentSplitsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$TransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get weightGrams =>
      $composableBuilder(
          column: $table.weightGrams,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get measuredKarat =>
      $composableBuilder(
          column: $table.measuredKarat,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get base22Mru =>
      $composableBuilder(
          column: $table.base22Mru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get totalMru =>
      $composableBuilder(
          column: $table.totalMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$GoldBatchesTableFilterComposer get batchId {
    final $$GoldBatchesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.batchId,
        referencedTable: $db.goldBatches,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GoldBatchesTableFilterComposer(
              $db: $db,
              $table: $db.goldBatches,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$CustomersTableFilterComposer get customerId {
    final $$CustomersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableFilterComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> paymentSplitsRefs(
      Expression<bool> Function($$PaymentSplitsTableFilterComposer f) f) {
    final $$PaymentSplitsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.paymentSplits,
        getReferencedColumn: (t) => t.transactionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentSplitsTableFilterComposer(
              $db: $db,
              $table: $db.paymentSplits,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get weightGrams => $composableBuilder(
      column: $table.weightGrams, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get measuredKarat => $composableBuilder(
      column: $table.measuredKarat,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get base22Mru => $composableBuilder(
      column: $table.base22Mru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get totalMru => $composableBuilder(
      column: $table.totalMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$GoldBatchesTableOrderingComposer get batchId {
    final $$GoldBatchesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.batchId,
        referencedTable: $db.goldBatches,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GoldBatchesTableOrderingComposer(
              $db: $db,
              $table: $db.goldBatches,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$CustomersTableOrderingComposer get customerId {
    final $$CustomersTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableOrderingComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get weightGrams =>
      $composableBuilder(
          column: $table.weightGrams, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get measuredKarat =>
      $composableBuilder(
          column: $table.measuredKarat, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get base22Mru =>
      $composableBuilder(column: $table.base22Mru, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get totalMru =>
      $composableBuilder(column: $table.totalMru, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$GoldBatchesTableAnnotationComposer get batchId {
    final $$GoldBatchesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.batchId,
        referencedTable: $db.goldBatches,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GoldBatchesTableAnnotationComposer(
              $db: $db,
              $table: $db.goldBatches,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$CustomersTableAnnotationComposer get customerId {
    final $$CustomersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableAnnotationComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> paymentSplitsRefs<T extends Object>(
      Expression<T> Function($$PaymentSplitsTableAnnotationComposer a) f) {
    final $$PaymentSplitsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.paymentSplits,
        getReferencedColumn: (t) => t.transactionId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$PaymentSplitsTableAnnotationComposer(
              $db: $db,
              $table: $db.paymentSplits,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TransactionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TransactionsTable,
    GoldTransaction,
    $$TransactionsTableFilterComposer,
    $$TransactionsTableOrderingComposer,
    $$TransactionsTableAnnotationComposer,
    $$TransactionsTableCreateCompanionBuilder,
    $$TransactionsTableUpdateCompanionBuilder,
    (GoldTransaction, $$TransactionsTableReferences),
    GoldTransaction,
    PrefetchHooks Function(
        {bool batchId, bool customerId, bool paymentSplitsRefs})> {
  $$TransactionsTableTableManager(_$AppDatabase db, $TransactionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> batchId = const Value.absent(),
            Value<String?> customerId = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<Decimal> weightGrams = const Value.absent(),
            Value<Decimal> measuredKarat = const Value.absent(),
            Value<Decimal> base22Mru = const Value.absent(),
            Value<Decimal> totalMru = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsCompanion(
            id: id,
            batchId: batchId,
            customerId: customerId,
            type: type,
            weightGrams: weightGrams,
            measuredKarat: measuredKarat,
            base22Mru: base22Mru,
            totalMru: totalMru,
            syncStatus: syncStatus,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String batchId,
            Value<String?> customerId = const Value.absent(),
            required String type,
            required Decimal weightGrams,
            required Decimal measuredKarat,
            required Decimal base22Mru,
            required Decimal totalMru,
            Value<String> syncStatus = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              TransactionsCompanion.insert(
            id: id,
            batchId: batchId,
            customerId: customerId,
            type: type,
            weightGrams: weightGrams,
            measuredKarat: measuredKarat,
            base22Mru: base22Mru,
            totalMru: totalMru,
            syncStatus: syncStatus,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$TransactionsTable, GoldTransaction>(table),
                    $$TransactionsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {batchId = false,
              customerId = false,
              paymentSplitsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (paymentSplitsRefs) db.paymentSplits
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (batchId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.batchId,
                    referencedTable:
                        $$TransactionsTableReferences._batchIdTable(db),
                    referencedColumn:
                        $$TransactionsTableReferences._batchIdTable(db).id,
                  ) as T;
                }
                if (customerId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.customerId,
                    referencedTable:
                        $$TransactionsTableReferences._customerIdTable(db),
                    referencedColumn:
                        $$TransactionsTableReferences._customerIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (paymentSplitsRefs)
                    await $_getPrefetchedDataByColumns<
                            GoldTransaction,
                            $TransactionsTable,
                            PaymentSplit,
                            $PaymentSplitsTable>(
                        currentTable: table,
                        referencedTable: $$TransactionsTableReferences
                            ._paymentSplitsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$TransactionsTableReferences(db, table, p0)
                                .paymentSplitsRefs,
                        currentColumn: 'id',
                        referencedColumn: 'transaction_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$TransactionsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TransactionsTable,
    GoldTransaction,
    $$TransactionsTableFilterComposer,
    $$TransactionsTableOrderingComposer,
    $$TransactionsTableAnnotationComposer,
    $$TransactionsTableCreateCompanionBuilder,
    $$TransactionsTableUpdateCompanionBuilder,
    (GoldTransaction, $$TransactionsTableReferences),
    GoldTransaction,
    PrefetchHooks Function(
        {bool batchId, bool customerId, bool paymentSplitsRefs})>;
typedef $$PaymentSplitsTableCreateCompanionBuilder = PaymentSplitsCompanion
    Function({
  required String id,
  required String transactionId,
  required String method,
  required Decimal amountMru,
  Value<String?> receiptPath,
  Value<int> rowid,
});
typedef $$PaymentSplitsTableUpdateCompanionBuilder = PaymentSplitsCompanion
    Function({
  Value<String> id,
  Value<String> transactionId,
  Value<String> method,
  Value<Decimal> amountMru,
  Value<String?> receiptPath,
  Value<int> rowid,
});

final class $$PaymentSplitsTableReferences
    extends BaseReferences<_$AppDatabase, $PaymentSplitsTable, PaymentSplit> {
  $$PaymentSplitsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $TransactionsTable _transactionIdTable(_$AppDatabase db) =>
      db.transactions
          .createAlias('payment_splits__transaction_id__transactions__id');

  $$TransactionsTableProcessedTableManager get transactionId {
    final $_column = $_itemColumn<String>('transaction_id')!;

    final manager = $$TransactionsTableTableManager($_db, $_db.transactions)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_transactionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$PaymentSplitsTableFilterComposer
    extends Composer<_$AppDatabase, $PaymentSplitsTable> {
  $$PaymentSplitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get method => $composableBuilder(
      column: $table.method, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get amountMru =>
      $composableBuilder(
          column: $table.amountMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => ColumnFilters(column));

  $$TransactionsTableFilterComposer get transactionId {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.transactionId,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableFilterComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PaymentSplitsTableOrderingComposer
    extends Composer<_$AppDatabase, $PaymentSplitsTable> {
  $$PaymentSplitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get method => $composableBuilder(
      column: $table.method, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get amountMru => $composableBuilder(
      column: $table.amountMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => ColumnOrderings(column));

  $$TransactionsTableOrderingComposer get transactionId {
    final $$TransactionsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.transactionId,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableOrderingComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PaymentSplitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PaymentSplitsTable> {
  $$PaymentSplitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get amountMru =>
      $composableBuilder(column: $table.amountMru, builder: (column) => column);

  GeneratedColumn<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => column);

  $$TransactionsTableAnnotationComposer get transactionId {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.transactionId,
        referencedTable: $db.transactions,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TransactionsTableAnnotationComposer(
              $db: $db,
              $table: $db.transactions,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$PaymentSplitsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $PaymentSplitsTable,
    PaymentSplit,
    $$PaymentSplitsTableFilterComposer,
    $$PaymentSplitsTableOrderingComposer,
    $$PaymentSplitsTableAnnotationComposer,
    $$PaymentSplitsTableCreateCompanionBuilder,
    $$PaymentSplitsTableUpdateCompanionBuilder,
    (PaymentSplit, $$PaymentSplitsTableReferences),
    PaymentSplit,
    PrefetchHooks Function({bool transactionId})> {
  $$PaymentSplitsTableTableManager(_$AppDatabase db, $PaymentSplitsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PaymentSplitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PaymentSplitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PaymentSplitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> transactionId = const Value.absent(),
            Value<String> method = const Value.absent(),
            Value<Decimal> amountMru = const Value.absent(),
            Value<String?> receiptPath = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PaymentSplitsCompanion(
            id: id,
            transactionId: transactionId,
            method: method,
            amountMru: amountMru,
            receiptPath: receiptPath,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String transactionId,
            required String method,
            required Decimal amountMru,
            Value<String?> receiptPath = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              PaymentSplitsCompanion.insert(
            id: id,
            transactionId: transactionId,
            method: method,
            amountMru: amountMru,
            receiptPath: receiptPath,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$PaymentSplitsTable, PaymentSplit>(table),
                    $$PaymentSplitsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({transactionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (transactionId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.transactionId,
                    referencedTable:
                        $$PaymentSplitsTableReferences._transactionIdTable(db),
                    referencedColumn: $$PaymentSplitsTableReferences
                        ._transactionIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$PaymentSplitsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $PaymentSplitsTable,
    PaymentSplit,
    $$PaymentSplitsTableFilterComposer,
    $$PaymentSplitsTableOrderingComposer,
    $$PaymentSplitsTableAnnotationComposer,
    $$PaymentSplitsTableCreateCompanionBuilder,
    $$PaymentSplitsTableUpdateCompanionBuilder,
    (PaymentSplit, $$PaymentSplitsTableReferences),
    PaymentSplit,
    PrefetchHooks Function({bool transactionId})>;
typedef $$InvestorsTableCreateCompanionBuilder = InvestorsCompanion Function({
  required String id,
  required String fullName,
  Value<String?> phone,
  Value<Decimal> balanceMru,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$InvestorsTableUpdateCompanionBuilder = InvestorsCompanion Function({
  Value<String> id,
  Value<String> fullName,
  Value<String?> phone,
  Value<Decimal> balanceMru,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$InvestorsTableReferences
    extends BaseReferences<_$AppDatabase, $InvestorsTable, Investor> {
  $$InvestorsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$InvestorEntriesTable, List<InvestorEntry>>
      _investorEntriesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.investorEntries,
              aliasName: 'investors__id__investor_entries__investor_id');

  $$InvestorEntriesTableProcessedTableManager get investorEntriesRefs {
    final manager = $$InvestorEntriesTableTableManager(
            $_db, $_db.investorEntries)
        .filter((f) => f.investorId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache =
        $_typedResult.readTableOrNull(_investorEntriesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$InvestorsTableFilterComposer
    extends Composer<_$AppDatabase, $InvestorsTable> {
  $$InvestorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get balanceMru =>
      $composableBuilder(
          column: $table.balanceMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  Expression<bool> investorEntriesRefs(
      Expression<bool> Function($$InvestorEntriesTableFilterComposer f) f) {
    final $$InvestorEntriesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.investorEntries,
        getReferencedColumn: (t) => t.investorId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InvestorEntriesTableFilterComposer(
              $db: $db,
              $table: $db.investorEntries,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$InvestorsTableOrderingComposer
    extends Composer<_$AppDatabase, $InvestorsTable> {
  $$InvestorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fullName => $composableBuilder(
      column: $table.fullName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get balanceMru => $composableBuilder(
      column: $table.balanceMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$InvestorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $InvestorsTable> {
  $$InvestorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get balanceMru =>
      $composableBuilder(
          column: $table.balanceMru, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> investorEntriesRefs<T extends Object>(
      Expression<T> Function($$InvestorEntriesTableAnnotationComposer a) f) {
    final $$InvestorEntriesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.investorEntries,
        getReferencedColumn: (t) => t.investorId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InvestorEntriesTableAnnotationComposer(
              $db: $db,
              $table: $db.investorEntries,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$InvestorsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $InvestorsTable,
    Investor,
    $$InvestorsTableFilterComposer,
    $$InvestorsTableOrderingComposer,
    $$InvestorsTableAnnotationComposer,
    $$InvestorsTableCreateCompanionBuilder,
    $$InvestorsTableUpdateCompanionBuilder,
    (Investor, $$InvestorsTableReferences),
    Investor,
    PrefetchHooks Function({bool investorEntriesRefs})> {
  $$InvestorsTableTableManager(_$AppDatabase db, $InvestorsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InvestorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InvestorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InvestorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> fullName = const Value.absent(),
            Value<String?> phone = const Value.absent(),
            Value<Decimal> balanceMru = const Value.absent(),
            Value<DateTime> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvestorsCompanion(
            id: id,
            fullName: fullName,
            phone: phone,
            balanceMru: balanceMru,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String fullName,
            Value<String?> phone = const Value.absent(),
            Value<Decimal> balanceMru = const Value.absent(),
            required DateTime updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              InvestorsCompanion.insert(
            id: id,
            fullName: fullName,
            phone: phone,
            balanceMru: balanceMru,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$InvestorsTable, Investor>(table),
                    $$InvestorsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({investorEntriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (investorEntriesRefs) db.investorEntries
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (investorEntriesRefs)
                    await $_getPrefetchedDataByColumns<
                            Investor,
                            $InvestorsTable,
                            InvestorEntry,
                            $InvestorEntriesTable>(
                        currentTable: table,
                        referencedTable: $$InvestorsTableReferences
                            ._investorEntriesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$InvestorsTableReferences(db, table, p0)
                                .investorEntriesRefs,
                        currentColumn: 'id',
                        referencedColumn: 'investor_id',
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$InvestorsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $InvestorsTable,
    Investor,
    $$InvestorsTableFilterComposer,
    $$InvestorsTableOrderingComposer,
    $$InvestorsTableAnnotationComposer,
    $$InvestorsTableCreateCompanionBuilder,
    $$InvestorsTableUpdateCompanionBuilder,
    (Investor, $$InvestorsTableReferences),
    Investor,
    PrefetchHooks Function({bool investorEntriesRefs})>;
typedef $$InvestorEntriesTableCreateCompanionBuilder = InvestorEntriesCompanion
    Function({
  required String id,
  required String investorId,
  required String type,
  required Decimal amountMru,
  required String paymentMethod,
  Value<Decimal?> goldWeightGrams,
  Value<Decimal?> goldKarat,
  Value<String?> note,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$InvestorEntriesTableUpdateCompanionBuilder = InvestorEntriesCompanion
    Function({
  Value<String> id,
  Value<String> investorId,
  Value<String> type,
  Value<Decimal> amountMru,
  Value<String> paymentMethod,
  Value<Decimal?> goldWeightGrams,
  Value<Decimal?> goldKarat,
  Value<String?> note,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$InvestorEntriesTableReferences extends BaseReferences<
    _$AppDatabase, $InvestorEntriesTable, InvestorEntry> {
  $$InvestorEntriesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $InvestorsTable _investorIdTable(_$AppDatabase db) =>
      db.investors.createAlias('investor_entries__investor_id__investors__id');

  $$InvestorsTableProcessedTableManager get investorId {
    final $_column = $_itemColumn<String>('investor_id')!;

    final manager = $$InvestorsTableTableManager($_db, $_db.investors)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_investorIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$InvestorEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $InvestorEntriesTable> {
  $$InvestorEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get amountMru =>
      $composableBuilder(
          column: $table.amountMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal?, Decimal, String>
      get goldWeightGrams => $composableBuilder(
          column: $table.goldWeightGrams,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnWithTypeConverterFilters<Decimal?, Decimal, String> get goldKarat =>
      $composableBuilder(
          column: $table.goldKarat,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$InvestorsTableFilterComposer get investorId {
    final $$InvestorsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.investorId,
        referencedTable: $db.investors,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InvestorsTableFilterComposer(
              $db: $db,
              $table: $db.investors,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$InvestorEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $InvestorEntriesTable> {
  $$InvestorEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get amountMru => $composableBuilder(
      column: $table.amountMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get goldWeightGrams => $composableBuilder(
      column: $table.goldWeightGrams,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get goldKarat => $composableBuilder(
      column: $table.goldKarat, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$InvestorsTableOrderingComposer get investorId {
    final $$InvestorsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.investorId,
        referencedTable: $db.investors,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InvestorsTableOrderingComposer(
              $db: $db,
              $table: $db.investors,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$InvestorEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $InvestorEntriesTable> {
  $$InvestorEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get amountMru =>
      $composableBuilder(column: $table.amountMru, builder: (column) => column);

  GeneratedColumn<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal?, String> get goldWeightGrams =>
      $composableBuilder(
          column: $table.goldWeightGrams, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal?, String> get goldKarat =>
      $composableBuilder(column: $table.goldKarat, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$InvestorsTableAnnotationComposer get investorId {
    final $$InvestorsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.investorId,
        referencedTable: $db.investors,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$InvestorsTableAnnotationComposer(
              $db: $db,
              $table: $db.investors,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$InvestorEntriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $InvestorEntriesTable,
    InvestorEntry,
    $$InvestorEntriesTableFilterComposer,
    $$InvestorEntriesTableOrderingComposer,
    $$InvestorEntriesTableAnnotationComposer,
    $$InvestorEntriesTableCreateCompanionBuilder,
    $$InvestorEntriesTableUpdateCompanionBuilder,
    (InvestorEntry, $$InvestorEntriesTableReferences),
    InvestorEntry,
    PrefetchHooks Function({bool investorId})> {
  $$InvestorEntriesTableTableManager(
      _$AppDatabase db, $InvestorEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$InvestorEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$InvestorEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$InvestorEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> investorId = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<Decimal> amountMru = const Value.absent(),
            Value<String> paymentMethod = const Value.absent(),
            Value<Decimal?> goldWeightGrams = const Value.absent(),
            Value<Decimal?> goldKarat = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              InvestorEntriesCompanion(
            id: id,
            investorId: investorId,
            type: type,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            goldWeightGrams: goldWeightGrams,
            goldKarat: goldKarat,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String investorId,
            required String type,
            required Decimal amountMru,
            required String paymentMethod,
            Value<Decimal?> goldWeightGrams = const Value.absent(),
            Value<Decimal?> goldKarat = const Value.absent(),
            Value<String?> note = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              InvestorEntriesCompanion.insert(
            id: id,
            investorId: investorId,
            type: type,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            goldWeightGrams: goldWeightGrams,
            goldKarat: goldKarat,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$InvestorEntriesTable, InvestorEntry>(table),
                    $$InvestorEntriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({investorId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (investorId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.investorId,
                    referencedTable:
                        $$InvestorEntriesTableReferences._investorIdTable(db),
                    referencedColumn: $$InvestorEntriesTableReferences
                        ._investorIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$InvestorEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $InvestorEntriesTable,
    InvestorEntry,
    $$InvestorEntriesTableFilterComposer,
    $$InvestorEntriesTableOrderingComposer,
    $$InvestorEntriesTableAnnotationComposer,
    $$InvestorEntriesTableCreateCompanionBuilder,
    $$InvestorEntriesTableUpdateCompanionBuilder,
    (InvestorEntry, $$InvestorEntriesTableReferences),
    InvestorEntry,
    PrefetchHooks Function({bool investorId})>;
typedef $$CustomerSettlementsTableCreateCompanionBuilder
    = CustomerSettlementsCompanion Function({
  required String id,
  required String customerId,
  required String kind,
  required Decimal amountMru,
  required String paymentMethod,
  Value<String?> receiptPath,
  Value<String?> note,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$CustomerSettlementsTableUpdateCompanionBuilder
    = CustomerSettlementsCompanion Function({
  Value<String> id,
  Value<String> customerId,
  Value<String> kind,
  Value<Decimal> amountMru,
  Value<String> paymentMethod,
  Value<String?> receiptPath,
  Value<String?> note,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$CustomerSettlementsTableReferences extends BaseReferences<
    _$AppDatabase, $CustomerSettlementsTable, CustomerSettlement> {
  $$CustomerSettlementsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $CustomersTable _customerIdTable(_$AppDatabase db) => db.customers
      .createAlias('customer_settlements__customer_id__customers__id');

  $$CustomersTableProcessedTableManager get customerId {
    final $_column = $_itemColumn<String>('customer_id')!;

    final manager = $$CustomersTableTableManager($_db, $_db.customers)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_customerIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$CustomerSettlementsTableFilterComposer
    extends Composer<_$AppDatabase, $CustomerSettlementsTable> {
  $$CustomerSettlementsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get amountMru =>
      $composableBuilder(
          column: $table.amountMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  $$CustomersTableFilterComposer get customerId {
    final $$CustomersTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableFilterComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CustomerSettlementsTableOrderingComposer
    extends Composer<_$AppDatabase, $CustomerSettlementsTable> {
  $$CustomerSettlementsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind => $composableBuilder(
      column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get amountMru => $composableBuilder(
      column: $table.amountMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  $$CustomersTableOrderingComposer get customerId {
    final $$CustomersTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableOrderingComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CustomerSettlementsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CustomerSettlementsTable> {
  $$CustomerSettlementsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get amountMru =>
      $composableBuilder(column: $table.amountMru, builder: (column) => column);

  GeneratedColumn<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => column);

  GeneratedColumn<String> get receiptPath => $composableBuilder(
      column: $table.receiptPath, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$CustomersTableAnnotationComposer get customerId {
    final $$CustomersTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.customerId,
        referencedTable: $db.customers,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CustomersTableAnnotationComposer(
              $db: $db,
              $table: $db.customers,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CustomerSettlementsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CustomerSettlementsTable,
    CustomerSettlement,
    $$CustomerSettlementsTableFilterComposer,
    $$CustomerSettlementsTableOrderingComposer,
    $$CustomerSettlementsTableAnnotationComposer,
    $$CustomerSettlementsTableCreateCompanionBuilder,
    $$CustomerSettlementsTableUpdateCompanionBuilder,
    (CustomerSettlement, $$CustomerSettlementsTableReferences),
    CustomerSettlement,
    PrefetchHooks Function({bool customerId})> {
  $$CustomerSettlementsTableTableManager(
      _$AppDatabase db, $CustomerSettlementsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomerSettlementsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomerSettlementsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomerSettlementsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> customerId = const Value.absent(),
            Value<String> kind = const Value.absent(),
            Value<Decimal> amountMru = const Value.absent(),
            Value<String> paymentMethod = const Value.absent(),
            Value<String?> receiptPath = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomerSettlementsCompanion(
            id: id,
            customerId: customerId,
            kind: kind,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            receiptPath: receiptPath,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String customerId,
            required String kind,
            required Decimal amountMru,
            required String paymentMethod,
            Value<String?> receiptPath = const Value.absent(),
            Value<String?> note = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              CustomerSettlementsCompanion.insert(
            id: id,
            customerId: customerId,
            kind: kind,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            receiptPath: receiptPath,
            note: note,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CustomerSettlementsTable, CustomerSettlement>(
                        table),
                    $$CustomerSettlementsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({customerId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (customerId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.customerId,
                    referencedTable: $$CustomerSettlementsTableReferences
                        ._customerIdTable(db),
                    referencedColumn: $$CustomerSettlementsTableReferences
                        ._customerIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$CustomerSettlementsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CustomerSettlementsTable,
    CustomerSettlement,
    $$CustomerSettlementsTableFilterComposer,
    $$CustomerSettlementsTableOrderingComposer,
    $$CustomerSettlementsTableAnnotationComposer,
    $$CustomerSettlementsTableCreateCompanionBuilder,
    $$CustomerSettlementsTableUpdateCompanionBuilder,
    (CustomerSettlement, $$CustomerSettlementsTableReferences),
    CustomerSettlement,
    PrefetchHooks Function({bool customerId})>;
typedef $$CashboxEntriesTableCreateCompanionBuilder = CashboxEntriesCompanion
    Function({
  required String id,
  required String type,
  required Decimal amountMru,
  Value<String> paymentMethod,
  Value<String?> category,
  Value<String?> note,
  Value<String?> referenceTxId,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$CashboxEntriesTableUpdateCompanionBuilder = CashboxEntriesCompanion
    Function({
  Value<String> id,
  Value<String> type,
  Value<Decimal> amountMru,
  Value<String> paymentMethod,
  Value<String?> category,
  Value<String?> note,
  Value<String?> referenceTxId,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$CashboxEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $CashboxEntriesTable> {
  $$CashboxEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnWithTypeConverterFilters<Decimal, Decimal, String> get amountMru =>
      $composableBuilder(
          column: $table.amountMru,
          builder: (column) => ColumnWithTypeConverterFilters(column));

  ColumnFilters<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get referenceTxId => $composableBuilder(
      column: $table.referenceTxId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$CashboxEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CashboxEntriesTable> {
  $$CashboxEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get amountMru => $composableBuilder(
      column: $table.amountMru, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category => $composableBuilder(
      column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get referenceTxId => $composableBuilder(
      column: $table.referenceTxId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$CashboxEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CashboxEntriesTable> {
  $$CashboxEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Decimal, String> get amountMru =>
      $composableBuilder(column: $table.amountMru, builder: (column) => column);

  GeneratedColumn<String> get paymentMethod => $composableBuilder(
      column: $table.paymentMethod, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get referenceTxId => $composableBuilder(
      column: $table.referenceTxId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$CashboxEntriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CashboxEntriesTable,
    CashboxEntry,
    $$CashboxEntriesTableFilterComposer,
    $$CashboxEntriesTableOrderingComposer,
    $$CashboxEntriesTableAnnotationComposer,
    $$CashboxEntriesTableCreateCompanionBuilder,
    $$CashboxEntriesTableUpdateCompanionBuilder,
    (
      CashboxEntry,
      BaseReferences<_$AppDatabase, $CashboxEntriesTable, CashboxEntry>
    ),
    CashboxEntry,
    PrefetchHooks Function()> {
  $$CashboxEntriesTableTableManager(
      _$AppDatabase db, $CashboxEntriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CashboxEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CashboxEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CashboxEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<Decimal> amountMru = const Value.absent(),
            Value<String> paymentMethod = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<String?> referenceTxId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CashboxEntriesCompanion(
            id: id,
            type: type,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            category: category,
            note: note,
            referenceTxId: referenceTxId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String type,
            required Decimal amountMru,
            Value<String> paymentMethod = const Value.absent(),
            Value<String?> category = const Value.absent(),
            Value<String?> note = const Value.absent(),
            Value<String?> referenceTxId = const Value.absent(),
            required DateTime createdAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              CashboxEntriesCompanion.insert(
            id: id,
            type: type,
            amountMru: amountMru,
            paymentMethod: paymentMethod,
            category: category,
            note: note,
            referenceTxId: referenceTxId,
            createdAt: createdAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CashboxEntriesTable, CashboxEntry>(table),
                    BaseReferences<_$AppDatabase, $CashboxEntriesTable,
                        CashboxEntry>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CashboxEntriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CashboxEntriesTable,
    CashboxEntry,
    $$CashboxEntriesTableFilterComposer,
    $$CashboxEntriesTableOrderingComposer,
    $$CashboxEntriesTableAnnotationComposer,
    $$CashboxEntriesTableCreateCompanionBuilder,
    $$CashboxEntriesTableUpdateCompanionBuilder,
    (
      CashboxEntry,
      BaseReferences<_$AppDatabase, $CashboxEntriesTable, CashboxEntry>
    ),
    CashboxEntry,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CustomersTableTableManager get customers =>
      $$CustomersTableTableManager(_db, _db.customers);
  $$GoldBatchesTableTableManager get goldBatches =>
      $$GoldBatchesTableTableManager(_db, _db.goldBatches);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$PaymentSplitsTableTableManager get paymentSplits =>
      $$PaymentSplitsTableTableManager(_db, _db.paymentSplits);
  $$InvestorsTableTableManager get investors =>
      $$InvestorsTableTableManager(_db, _db.investors);
  $$InvestorEntriesTableTableManager get investorEntries =>
      $$InvestorEntriesTableTableManager(_db, _db.investorEntries);
  $$CustomerSettlementsTableTableManager get customerSettlements =>
      $$CustomerSettlementsTableTableManager(_db, _db.customerSettlements);
  $$CashboxEntriesTableTableManager get cashboxEntries =>
      $$CashboxEntriesTableTableManager(_db, _db.cashboxEntries);
}
