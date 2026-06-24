import 'package:sqflite/sqflite.dart' as sqflite;

void main() async {
  final path = await sqflite.getDatabasesPath();
  print(path);
}
