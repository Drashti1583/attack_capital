import 'package:hive/hive.dart';

@HiveType(typeId: 2)
class Session extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  DateTime createdAt;

  @HiveField(2)
  DateTime? endedAt;

  @HiveField(3)
  bool isActive;

  @HiveField(4)
  String patientId;

  Session({
    required this.id,
    required this.createdAt,
    this.endedAt,
    this.isActive = true,
    required this.patientId,
  });
}

class SessionAdapter extends TypeAdapter<Session> {
  @override
  final int typeId = 2;

  @override
  Session read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{};
    for (var i = 0; i < numOfFields; i++) {
      final key = reader.readByte();
      fields[key] = reader.read();
    }
    return Session(
      id: fields[0] as String,
      createdAt: fields[1] as DateTime,
      endedAt: fields[2] as DateTime?,
      isActive: fields[3] as bool,
      patientId: fields[4] as String,
    );
  }

  @override
  void write(BinaryWriter writer, Session obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.endedAt)
      ..writeByte(3)
      ..write(obj.isActive)
      ..writeByte(4)
      ..write(obj.patientId);
  }
}
