import 'package:hive/hive.dart';

@HiveType(typeId: 0)
class AudioChunk extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String sessionId;

  @HiveField(2)
  String localPath;

  @HiveField(3)
  int index;

  @HiveField(4)
  AudioChunkStatus status;

  AudioChunk({
    required this.id,
    required this.sessionId,
    required this.localPath,
    required this.index,
    required this.status,
  });
}

@HiveType(typeId: 1)
enum AudioChunkStatus {
  @HiveField(0)
  pending,
  @HiveField(1)
  uploading,
  @HiveField(2)
  uploaded,
  @HiveField(3)
  failed,
}

class AudioChunkAdapter extends TypeAdapter<AudioChunk> {
  @override
  final int typeId = 0;

  @override
  AudioChunk read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{};
    for (var i = 0; i < numOfFields; i++) {
      final key = reader.readByte();
      fields[key] = reader.read();
    }
    return AudioChunk(
      id: fields[0] as String,
      sessionId: fields[1] as String,
      localPath: fields[2] as String,
      index: fields[3] as int,
      status: fields[4] as AudioChunkStatus,
    );
  }

  @override
  void write(BinaryWriter writer, AudioChunk obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.sessionId)
      ..writeByte(2)
      ..write(obj.localPath)
      ..writeByte(3)
      ..write(obj.index)
      ..writeByte(4)
      ..write(obj.status);
  }
}

class AudioChunkStatusAdapter extends TypeAdapter<AudioChunkStatus> {
  @override
  final int typeId = 1;

  @override
  AudioChunkStatus read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return AudioChunkStatus.pending;
      case 1:
        return AudioChunkStatus.uploading;
      case 2:
        return AudioChunkStatus.uploaded;
      case 3:
        return AudioChunkStatus.failed;
      default:
        return AudioChunkStatus.pending;
    }
  }

  @override
  void write(BinaryWriter writer, AudioChunkStatus obj) {
    switch (obj) {
      case AudioChunkStatus.pending:
        writer.writeByte(0);
        break;
      case AudioChunkStatus.uploading:
        writer.writeByte(1);
        break;
      case AudioChunkStatus.uploaded:
        writer.writeByte(2);
        break;
      case AudioChunkStatus.failed:
        writer.writeByte(3);
        break;
    }
  }
}
