import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Tarayıcı: SQLite'ın WebAssembly sürümü (sqlite3.wasm) sayfanın içinde çalışır;
/// veritabanı dosyası tarayıcının IndexedDB deposunda saklanır.
DatabaseFactory veritabaniFabrikasi() => databaseFactoryFfiWebNoWebWorker;
