import 'package:hive/hive.dart';

@HiveType(typeId: 3)
class Patient extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String phone;

  @HiveField(3)
  DateTime createdAt;

   @HiveField(4)
   String? photoPath;

  Patient({
    required this.id,
    required this.name,
    required this.phone,
    required this.createdAt,
    this.photoPath,
  });
}

class PatientAdapter extends TypeAdapter<Patient> {
  @override
  final int typeId = 3;

  @override
  Patient read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{};
    for (var i = 0; i < numOfFields; i++) {
      final key = reader.readByte();
      fields[key] = reader.read();
    }
    return Patient(
      id: fields[0] as String,
      name: fields[1] as String,
      phone: fields[2] as String,
      createdAt: fields[3] as DateTime,
      photoPath: fields[4] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Patient obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.phone)
      ..writeByte(3)
      ..write(obj.createdAt)
      ..writeByte(4)
      ..write(obj.photoPath);
  }
}
