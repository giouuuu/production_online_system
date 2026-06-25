import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/production/2_presentation/bloc/production_stage_workspace_bloc.dart';
import 'package:production_inventory_system/features/production/2_presentation/screens/production_stage_workspace_screen.dart';

class EmbroideryStageWorkspaceScreen extends StatelessWidget {
  const EmbroideryStageWorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProductionStageWorkspaceBloc>(
      create: (_) => getIt<ProductionStageWorkspaceBloc>(),
      child: const ProductionStageWorkspaceScreen(stageLabel: 'Embroidery'),
    );
  }
}
