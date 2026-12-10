import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_data/core_data.dart';
import 'package:core_localization/generated/l10n.dart';
import 'package:core_utils/formatters/plate_market.dart';
import 'package:fines_plus/features/analytics/data/models/car_history_model.dart';
import 'package:fines_plus/features/analytics/data/models/event_model.dart';
import 'package:fines_plus/features/export/data/datasources/export/export_history_csv.dart';
import 'package:fines_plus/features/export/data/datasources/export/export_history_pdf.dart';
import 'package:fines_plus/features/export/data/repository/export_repository.dart';
import 'package:fines_plus/features/history/domain/history_repository.dart';
import 'package:fines_plus/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ExportCubit extends Cubit<void> {
  final ExportRepositoryImpl exportRepository;
  final ExportHistoryPdf exportPdf;
  final ExportHistoryCsv exportCsv;
  final SettingsCubit settingsCubit;

  ExportCubit({
    required this.exportRepository,
    required this.exportPdf,
    required this.exportCsv,
    required this.settingsCubit,
  }) : super(null);

  List<CarHistory> _toCarHistory(List<EventModel> history) =>
      exportRepository.convertEventsToCarHistory(history, convertAmount: settingsCubit.convertFromUAH);

  Future<File> exportPdfFile(String carNumber, List<EventModel> history) async {
    final carHistoryList = _toCarHistory(history);
    final pdfBytes = await exportPdf.generateBytes(carNumber, carHistoryList, currency: settingsCubit.state.currency);
    final dir = await getTemporaryDirectory();
    final safeCarNumber = carNumber.isEmpty ? "car" : carNumber;
    final file = File('${dir.path}/$safeCarNumber-history.pdf');
    return file.writeAsBytes(pdfBytes);
  }

Future<File> exportCsvFile(String carNumber, List<EventModel> history) async {
    final carHistoryList = _toCarHistory(history);
    final csvBytes = await exportCsv.generateBytes(carNumber, carHistoryList, currency: settingsCubit.state.currency);
    final dir = await getTemporaryDirectory();

    final safeCarNumber = carNumber.isEmpty ? "car" : carNumber;

    final file = File('${dir.path}/$safeCarNumber-history.csv');
    return file.writeAsBytes(csvBytes);
  }

  Future<File> exportBuyerReportFile(
    String carNumber,
    List<EventModel> history, {
    required String carMake,
    required String brandName,
    required String logoAssetPath,
    required bool includeFines,
    required PlateMarket plateMarket,
  }) async {
    final carHistoryList = _toCarHistory(history);

    List<FineHistory> finesHistory = [];
    // Brands without the fines check (AppConfig.finesCheckEnabled) have no
    // fines data at all, so skip the fetch and the whole section.
    if (includeFines) {
      try {
        // Anonymous/trial users (or anyone Firestore rejects) simply get a
        // report with an empty fines section instead of failing the export.
        finesHistory = await HistoryRepository(FirebaseFirestore.instance).getHistory(carNumber).first;
      } catch (_) {}
    }

    final pdfBytes = await exportPdf.generateBuyerReportBytes(
      carNumber: carNumber,
      carMake: carMake,
      history: carHistoryList,
      finesHistory: finesHistory,
      brandName: brandName,
      logoAssetPath: logoAssetPath,
      includeFines: includeFines,
      plateMarket: plateMarket,
      currency: settingsCubit.state.currency,
      distanceUnit: settingsCubit.state.unit == 'mil' ? S.current.mi : S.current.km,
    );
    final dir = await getTemporaryDirectory();
    final safeCarNumber = carNumber.isEmpty ? "car" : carNumber;
    final file = File('${dir.path}/$safeCarNumber-buyer-report.pdf');
    return file.writeAsBytes(pdfBytes);
  }
}
