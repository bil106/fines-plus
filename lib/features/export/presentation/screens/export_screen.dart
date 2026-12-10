// ignore_for_file: unused_element_parameter

import 'package:auto_route/auto_route.dart';
import 'package:core_localization/generated/l10n.dart';
import 'package:core_utils/share_helpers.dart';
import 'package:design_system/theme/app_brand_theme.dart';
import 'package:design_system/widget/app_page_app_bar.dart';
import 'package:design_system/constants/app_spacers.dart';
import 'package:fines_plus/core/extensions/ad_banner_widget.dart';
import 'package:fines_plus/features/export/presentation/widgets/export_card.dart';
import 'package:fines_plus/features/analytics/data/models/event_model.dart';
import 'package:fines_plus/features/export/data/datasources/export/export_history_csv.dart';
import 'package:fines_plus/features/export/data/datasources/export/export_history_pdf.dart';
import 'package:fines_plus/features/export/data/repository/export_repository.dart';
import 'package:fines_plus/features/export/data/repository/injector.dart';
import 'package:fines_plus/features/export/presentation/cubit/export_cubit.dart';
import 'package:fines_plus/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

@RoutePage()
class ExportScreen extends StatelessWidget {
  final List<EventModel> history;
  final String carNumber;
  final VoidCallback? onBack;

  const ExportScreen({super.key, required this.history, required this.carNumber, this.onBack});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ExportCubit(
        exportRepository: getIt<ExportRepositoryImpl>(),
        exportPdf: getIt<ExportHistoryPdf>(),
        exportCsv: getIt<ExportHistoryCsv>(),
        settingsCubit: context.read<SettingsCubit>(),
      ),
      child: _ExportScreenView(history: history, carNumber: carNumber, onBack: onBack ?? () {}),
    );
  }
}

class _ExportScreenView extends StatelessWidget {
  final List<EventModel> history;
  final String carNumber;
  final VoidCallback? onBack;

  const _ExportScreenView({required this.history, required this.carNumber, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.brandTheme.surfaceBg,
      appBar: AppPageAppBar(title: S.of(context).export_history, onBack: onBack),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ExportCard(
                          icon: Icons.picture_as_pdf,
                          label: S.of(context).pdf,
                          onTap: () => ShareHelpers.sharePdf(context, carNumber, history),
                        ),
                        ExportCard(
                          icon: Icons.table_chart,
                          label: S.of(context).csv,
                          onTap: () => ShareHelpers.shareCsv(context, history),
                        ),
                      ],
                    ),
                    AppSpacers.verticalMedium,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ExportCard(
                          icon: Icons.summarize,
                          label: S.of(context).buyer_report,
                          onTap: () => ShareHelpers.shareBuyerReport(context, carNumber, history),
                        ),
                      ],
                    ),

                    AppSpacers.verticalMaxMassive,
                    const AdBannerWidget(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
