import 'package:elo_vital/src/controller/auth_controller.dart';
import 'package:elo_vital/src/controller/routine_controller.dart';
import 'package:elo_vital/src/enums/environment_enum.dart';
import 'package:elo_vital/src/utils/app_pickers.dart';
import 'package:elo_vital/src/utils/form_validators.dart';
import 'package:elo_vital/src/widgets/app_text_field_widget.dart';
import 'package:elo_vital/src/widgets/error_message_widget.dart';
import 'package:elo_vital/src/widgets/loading_button_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Novo lembrete de remédio: nome, dosagem (opcional) e um ou mais horários.
/// O lembrete se repete todos os dias e passa a aparecer na rotina do Início.
class AddMedicineScreen extends StatefulWidget {
  const AddMedicineScreen({super.key});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final dosageController = TextEditingController();

  /// Horários escolhidos, sem repetição e em ordem.
  final List<TimeOfDay> times = [];
  String? timesError;

  bool get _useLocalData => EnvironmentEnum.useLocalData.value == 'true';

  @override
  void initState() {
    super.initState();
    // Começa sem o erro de uma tentativa anterior.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<RoutineController>().clearMedicineError();
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    dosageController.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await AppPickers.pickTime(
      context,
      helpText: 'Que horas é para tomar?',
    );
    if (picked == null || !mounted) return;

    final label = AppPickers.formatTime(picked);
    final alreadyAdded = times.any(
      (time) => AppPickers.formatTime(time) == label,
    );
    if (alreadyAdded) return;

    setState(() {
      times
        ..add(picked)
        ..sort(
          (a, b) =>
              (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
        );
      timesError = null;
    });
  }

  Future<void> _save() async {
    final hasTimes = times.isNotEmpty;
    setState(() {
      timesError = hasTimes ? null : 'Adicione pelo menos um horário.';
    });

    final isValid = formKey.currentState?.validate() ?? false;
    if (!isValid || !hasTimes) return;

    final userId = context.read<AuthController>().currentUser?.id;
    if (userId == null) return;

    final routineController = context.read<RoutineController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final saved = await routineController.addMedicine(
      userId: userId,
      name: nameController.text,
      dosage: dosageController.text,
      times: [for (final time in times) AppPickers.formatTime(time)],
    );
    if (!saved) return;

    navigator.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Lembrete de remédio criado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Novo remédio')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Qual remédio?', style: textTheme.headlineSmall),
                const SizedBox(height: 20),
                AppTextFieldWidget(
                  controller: nameController,
                  label: 'Nome do remédio',
                  hint: 'Ex.: Losartana',
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (value) => FormValidators.requiredField(
                    value,
                    'Digite o nome do remédio.',
                  ),
                ),
                const SizedBox(height: 16),
                AppTextFieldWidget(
                  controller: dosageController,
                  label: 'Dose (opcional)',
                  hint: 'Ex.: 1 comprimido, 50 mg',
                  textInputAction: TextInputAction.done,
                ),
                const SizedBox(height: 28),
                Text('Em quais horários?', style: textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  _useLocalData
                      ? 'Neste modo de teste, o lembrete vale só para hoje.'
                      : 'O lembrete se repete todos os dias.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                if (times.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final time in times)
                        InputChip(
                          label: Text(AppPickers.formatTime(time)),
                          labelStyle: textTheme.titleSmall,
                          deleteButtonTooltipMessage: 'Tirar este horário',
                          onDeleted: () => setState(() => times.remove(time)),
                        ),
                    ],
                  ),
                if (times.isNotEmpty) const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _addTime,
                  icon: const Icon(Icons.add_alarm),
                  label: const Text('Adicionar horário'),
                ),
                if (timesError != null) ...[
                  const SizedBox(height: 12),
                  ErrorMessageWidget(message: timesError!),
                ],
                const SizedBox(height: 28),
                Consumer<RoutineController>(
                  builder: (context, routineController, child) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (routineController.medicineErrorMessage != null) ...[
                          ErrorMessageWidget(
                            message: routineController.medicineErrorMessage!,
                          ),
                          const SizedBox(height: 16),
                        ],
                        LoadingButtonWidget(
                          label: 'Salvar lembrete',
                          isLoading: routineController.isSavingMedicine,
                          onPressed: _save,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
