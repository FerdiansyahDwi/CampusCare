import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/report_model.dart';
import 'cloudinary_service.dart';
import 'fcm_service.dart';
import 'notification_service.dart';

class OfflineReportService with WidgetsBindingObserver {
  OfflineReportService._();
  static final OfflineReportService instance = OfflineReportService._();

  static const String _dbName = 'campus_care_offline.db';
  static const String _tableReports = 'offline_reports';
  static const String _tableUserCache = 'user_profile_cache';

  final CloudinaryService _cloudinaryService = CloudinaryService();
  final StreamController<int> _changesController =
      StreamController<int>.broadcast();

  Database? _db;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _initialized = false;
  bool _isSyncing = false;
  int _changeTick = 0;

  bool get isSyncing => _isSyncing;

  /// Panggil sekali di main.dart setelah Firebase.initializeApp().
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await _getDb();
    WidgetsBinding.instance.addObserver(this);

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final hasInterface = results.any((r) => r != ConnectivityResult.none);
      if (hasInterface) {
        unawaited(syncPendingReports());
      }
    });

    unawaited(syncPendingReports());
  }

  void dispose() {
    _connectivitySub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(syncPendingReports());
    }
  }

  Future<Database> _getDb() async {
    if (_db != null) return _db!;

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    _db = await openDatabase(
      fullPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableReports (
            id TEXT PRIMARY KEY,
            userId TEXT NOT NULL,
            userName TEXT NOT NULL,
            nim TEXT NOT NULL,
            roomCode TEXT NOT NULL,
            roomName TEXT NOT NULL,
            category TEXT NOT NULL,
            title TEXT NOT NULL,
            imageUrl TEXT NOT NULL DEFAULT '',
            localImagePath TEXT NOT NULL DEFAULT '',
            syncStatus TEXT NOT NULL DEFAULT 'pending_sync',
            syncError TEXT NOT NULL DEFAULT '',
            createdAt INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE $_tableUserCache (
            userId TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            nim TEXT NOT NULL
          )
        ''');
      },
    );

    return _db!;
  }

  void _notifyChanged() {
    if (!_changesController.isClosed) {
      _changesController.add(++_changeTick);
    }
  }

  static bool isNetworkError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException ||
        error is http.ClientException) {
      return true;
    }
    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'deadline-exceeded' ||
          error.code == 'network-request-failed';
    }
    return false;
  }

  /// Cek tidak hanya ikon WiFi/Data, tetapi juga akses DNS internet sebenarnya.
  Future<bool> hasInternetConnection() async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasInterface = results.any((r) => r != ConnectivityResult.none);
      if (!hasInterface) return false;

      final lookup = await InternetAddress.lookup('firestore.googleapis.com')
          .timeout(const Duration(seconds: 3));
      return lookup.isNotEmpty && lookup.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Simpan cache nama & NIM agar tetap akurat saat membuat laporan offline.
  Future<void> cacheUserProfile({
    required String userId,
    required String name,
    required String nim,
  }) async {
    if (userId.isEmpty) return;
    final db = await _getDb();
    await db.insert(_tableUserCache, {
      'userId': userId,
      'name': name,
      'nim': nim,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<({String name, String nim})?> getCachedUserProfile(
    String userId,
  ) async {
    if (userId.isEmpty) return null;
    final db = await _getDb();
    final rows = await db.query(
      _tableUserCache,
      where: 'userId = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return (
      name: (rows.first['name'] ?? '').toString(),
      nim: (rows.first['nim'] ?? '').toString(),
    );
  }

  /// Salin foto dari folder cache sementara ke direktori permanen aplikasi.
  Future<String> _saveImagePermanently(File source, String reportId) async {
    final appDir = await getApplicationDocumentsDirectory();
    final offlineDir = Directory(p.join(appDir.path, 'offline_reports'));
    if (!await offlineDir.exists()) {
      await offlineDir.create(recursive: true);
    }

    final ext = p.extension(source.path);
    final safeExt = ext.isNotEmpty ? ext : '.jpg';
    final targetPath = p.join(offlineDir.path, '$reportId$safeExt');
    final copied = await source.copy(targetPath);
    return copied.path;
  }

  Future<void> _deleteLocalFileSafe(String filePath) async {
    if (filePath.isEmpty) return;
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<ReportModel> saveReportOffline({
    required String reportId,
    required String userId,
    required String userName,
    required String nim,
    required String roomCode,
    required String roomName,
    required String category,
    required String title,
    File? imageFile,
    String existingImageUrl = '',
    DateTime? createdAt,
  }) async {
    final db = await _getDb();

    String localImagePath = '';
    if (imageFile != null && existingImageUrl.isEmpty) {
      localImagePath = await _saveImagePermanently(imageFile, reportId);
    }

    final report = ReportModel(
      id: reportId,
      userId: userId,
      userName: userName,
      nim: nim,
      roomCode: roomCode,
      roomName: roomName,
      category: category,
      title: title,
      status: 'Belum Terkirim',
      imageUrl: existingImageUrl,
      createdAt: createdAt ?? DateTime.now(),
      isOfflinePending: true,
      localImagePath: localImagePath,
      syncStatus: 'pending_sync',
      syncError: '',
    );

    await db.insert(
      _tableReports,
      report.toLocalMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _notifyChanged();
    return report;
  }

  Future<List<ReportModel>> getPendingReports(String userId) async {
    if (userId.isEmpty) return const [];
    final db = await _getDb();
    final rows = await db.query(
      _tableReports,
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'createdAt DESC',
    );
    return rows.map((row) => ReportModel.fromLocalMap(row)).toList();
  }

  Future<ReportModel?> getPendingReportById(String reportId) async {
    final db = await _getDb();
    final rows = await db.query(
      _tableReports,
      where: 'id = ?',
      whereArgs: [reportId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ReportModel.fromLocalMap(rows.first);
  }

  Stream<List<ReportModel>> watchPendingReports(String userId) {
    if (userId.isEmpty) return Stream.value(const []);

    late final StreamController<List<ReportModel>> controller;
    StreamSubscription<int>? changeSub;

    Future<void> emitCurrent() async {
      if (controller.isClosed) return;
      try {
        final items = await getPendingReports(userId);
        if (!controller.isClosed) controller.add(items);
      } catch (_) {
        if (!controller.isClosed) controller.add(const []);
      }
    }

    controller = StreamController<List<ReportModel>>(
      onListen: () {
        unawaited(emitCurrent());
        changeSub = _changesController.stream.listen((_) {
          unawaited(emitCurrent());
        });
      },
      onCancel: () async {
        await changeSub?.cancel();
      },
    );

    return controller.stream;
  }

  Future<void> updateOfflineReportTitle(
    String reportId,
    String newTitle,
  ) async {
    final db = await _getDb();
    await db.update(
      _tableReports,
      {'title': newTitle.trim()},
      where: 'id = ?',
      whereArgs: [reportId],
    );
    _notifyChanged();
  }

  Future<void> updateOfflineReport({
    required String reportId,
    required String newTitle,
    File? newImageFile,
  }) async {
    final db = await _getDb();
    final existing = await getPendingReportById(reportId);

    final Map<String, dynamic> updates = {'title': newTitle.trim()};
    if (newImageFile != null) {
      if (existing != null) {
        await _deleteLocalFileSafe(existing.localImagePath);
      }
      final savedPath = await _saveImagePermanently(newImageFile, reportId);
      updates['localImagePath'] = savedPath;
      updates['imageUrl'] = '';
    }

    await db.update(
      _tableReports,
      updates,
      where: 'id = ?',
      whereArgs: [reportId],
    );
    _notifyChanged();
  }

  Future<void> deleteOfflineReport(String reportId) async {
    final db = await _getDb();
    final existing = await getPendingReportById(reportId);
    await db.delete(_tableReports, where: 'id = ?', whereArgs: [reportId]);
    if (existing != null) {
      await _deleteLocalFileSafe(existing.localImagePath);
    }
    _notifyChanged();
  }

  /// Kirim semua antrean milik user yang sedang login. Mengembalikan jumlah yang berhasil.
  Future<int> syncPendingReports() async {
    if (_isSyncing) return 0;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return 0;

    _isSyncing = true;
    int syncedCount = 0;

    try {
      final hasNet = await hasInternetConnection();
      if (!hasNet) return 0;

      final db = await _getDb();
      final rows = await db.query(
        _tableReports,
        where: 'userId = ?',
        whereArgs: [currentUser.uid],
        orderBy: 'createdAt ASC',
      );
      if (rows.isEmpty) return 0;

      for (final row in rows) {
        final report = ReportModel.fromLocalMap(row);

        await db.update(
          _tableReports,
          {'syncStatus': 'syncing', 'syncError': ''},
          where: 'id = ?',
          whereArgs: [report.id],
        );
        _notifyChanged();

        try {
          // 1. Upload foto ke Cloudinary jika belum punya URL
          String uploadedUrl = report.imageUrl;
          if (uploadedUrl.isEmpty && report.localImagePath.isNotEmpty) {
            final file = File(report.localImagePath);
            if (await file.exists()) {
              uploadedUrl = await _cloudinaryService.uploadImage(file);
              // Simpan URL ke SQLite segera supaya retry berikutnya tidak upload ulang
              await db.update(
                _tableReports,
                {'imageUrl': uploadedUrl},
                where: 'id = ?',
                whereArgs: [report.id],
              );
            }
          }

          // 2. Simpan ke Firestore dengan ID yang sama (idempotent / anti duplikat)
          final remoteReport = report.copyWith(
            status: 'Pending',
            imageUrl: uploadedUrl,
            isOfflinePending: false,
            localImagePath: '',
            syncStatus: 'synced',
            syncError: '',
          );

          await FirebaseFirestore.instance
              .collection('reports')
              .doc(report.id)
              .set(remoteReport.toMap())
              .timeout(const Duration(seconds: 15));

          // 3. Hapus antrean & file foto lokal segera setelah Firestore menerima
          await db.delete(
            _tableReports,
            where: 'id = ?',
            whereArgs: [report.id],
          );
          await _deleteLocalFileSafe(report.localImagePath);
          syncedCount++;
          _notifyChanged();

          // 4. Notifikasi terpisah agar kegagalan notif tidak mengulang upload laporan
          Future<void> safeAddStudentNotif() async {
            try {
              await NotificationService()
                  .addNotification(
                    userId: remoteReport.userId,
                    reportId: remoteReport.id,
                    title: 'Laporan Terkirim',
                    message:
                        'Laporan offline "${remoteReport.title}" di ${remoteReport.roomName} berhasil terkirim.',
                    type: 'create',
                  )
                  .timeout(const Duration(seconds: 6));
            } catch (_) {}
          }

          Future<void> safePushAdminFcm() async {
            try {
              await FcmService.instance
                  .notifyNewReport(reportId: remoteReport.id)
                  .timeout(const Duration(seconds: 8));
            } catch (_) {}
          }

          await Future.wait([safeAddStudentNotif(), safePushAdminFcm()]);
        } catch (e) {
          if (isNetworkError(e)) {
            await db.update(
              _tableReports,
              {
                'syncStatus': 'pending_sync',
                'syncError': 'Menunggu koneksi internet stabil.',
              },
              where: 'id = ?',
              whereArgs: [report.id],
            );
            _notifyChanged();
            break;
          } else {
            await db.update(
              _tableReports,
              {'syncStatus': 'failed', 'syncError': e.toString()},
              where: 'id = ?',
              whereArgs: [report.id],
            );
            _notifyChanged();
          }
        }
      }
    } finally {
      _isSyncing = false;
      _notifyChanged();
    }

    return syncedCount;
  }
}
